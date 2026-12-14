"""Load one month of BTS on-time flight data.

    python -m flights.load 2026 9
"""
import argparse
import csv
import io
import tempfile
import urllib.request
import zipfile
from datetime import date

import airportsdata

from flights.db import ROOT, connect

URL = ("https://transtats.bts.gov/PREZIP/"
       "On_Time_Reporting_Carrier_On_Time_Performance_1987_present_{year}_{month}.zip")
RAW = ROOT / "data" / "raw"

# BTS column -> staging_flight column
COLUMNS = {
    "FlightDate": "flight_date",
    "Reporting_Airline": "airline",
    "Flight_Number_Reporting_Airline": "flight_number",
    "Tail_Number": "tail_number",
    "Origin": "origin",
    "OriginCityName": "origin_city",
    "OriginState": "origin_state",
    "Dest": "dest",
    "DestCityName": "dest_city",
    "DestState": "dest_state",
    "CRSDepTime": "sched_dep_time",
    "DepDelay": "dep_delay",
    "CRSArrTime": "sched_arr_time",
    "CRSElapsedTime": "sched_elapsed",
    "ArrDelay": "arr_delay",
    "Cancelled": "cancelled",
    "Diverted": "diverted",
    "Distance": "distance",
    "LateAircraftDelay": "late_aircraft_delay",
}


def download(year, month):
    """Return the path to the month's zip, downloading it only if it isn't here yet."""
    path = RAW / f"{year}_{month:02d}.zip"
    if path.exists():
        return path
    RAW.mkdir(parents=True, exist_ok=True)
    part = path.with_suffix(".part")
    with urllib.request.urlopen(URL.format(year=year, month=month), timeout=60) as response:
        expected = int(response.headers["Content-Length"])
        with open(part, "wb") as out:
            while chunk := response.read(1 << 20):
                out.write(chunk)
    if part.stat().st_size != expected:
        raise IOError(f"{path.name}: got {part.stat().st_size} of {expected} bytes")
    if not zipfile.is_zipfile(part):  # BTS can send a "down for maintenance" page instead
        raise IOError(f"{path.name}: BTS sent something that is not a zip file")
    part.rename(path)  # only a complete download gets the real name
    return path


def trim_csv(zip_path, out, source_month):
    """Write the columns we keep to `out` as CSV. Returns the number of source rows."""
    with zipfile.ZipFile(zip_path) as archive:
        name = next(n for n in archive.namelist() if n.lower().endswith(".csv"))
        with archive.open(name) as raw:
            reader = csv.reader(io.TextIOWrapper(raw, encoding="utf-8", newline=""))
            header = next(reader)
            missing = [c for c in COLUMNS if c not in header]
            if missing:
                raise ValueError(f"{name} is missing columns: {', '.join(missing)}")
            keep = [header.index(c) for c in COLUMNS]
            writer = csv.writer(out)
            rows = 0
            for rows, row in enumerate(reader, 1):
                if len(row) != len(header):
                    raise ValueError(f"{name} line {rows + 1}: {len(row)} columns, "
                                     f"expected {len(header)}")
                writer.writerow([source_month, rows + 1] + [row[i] for i in keep])
    return rows


def load_month(conn, zip_path, source_month):
    """Replace one month in staging. All or nothing. Returns (source rows, staged rows)."""
    with conn, conn.cursor() as cur, tempfile.TemporaryFile("w+", encoding="utf-8",
                                                            newline="") as trimmed:
        source_rows = trim_csv(zip_path, trimmed, source_month)
        trimmed.seek(0)
        # delete first, so loading the same month twice doesn't double it
        cur.execute("DELETE FROM staging_flight WHERE source_month = %s", (source_month,))
        columns = ", ".join(["source_month", "source_line", *COLUMNS.values()])
        cur.copy_expert(f"COPY staging_flight ({columns}) FROM STDIN WITH (FORMAT csv)", trimmed)
        cur.execute("SELECT count(*) FROM staging_flight WHERE source_month = %s", (source_month,))
        staged_rows = cur.fetchone()[0]
        if staged_rows != source_rows:
            raise RuntimeError(f"source has {source_rows} rows but {staged_rows} were staged")
        cur.execute("""INSERT INTO load_log (source_month, source_rows, staged_rows)
                       VALUES (%s, %s, %s)
                       ON CONFLICT (source_month) DO UPDATE
                       SET source_rows = EXCLUDED.source_rows,
                           staged_rows = EXCLUDED.staged_rows,
                           loaded_at = now()""", (source_month, source_rows, staged_rows))
    return source_rows, staged_rows


def load_time_zones(conn):
    airports = airportsdata.load("IATA")
    # Palm Beach is DJT now, but months from before the change can still say PBI
    airports.setdefault("PBI", {**airports["DJT"], "iata": "PBI",
                                "name": "Palm Beach International Airport"})
    buffer = io.StringIO(newline="")
    csv.writer(buffer).writerows((a["iata"], a["name"], a["tz"])
                                 for a in airports.values() if a["tz"])
    buffer.seek(0)
    with conn, conn.cursor() as cur:
        cur.execute("DELETE FROM staging_airport_timezone")
        cur.copy_expert("COPY staging_airport_timezone FROM STDIN WITH (FORMAT csv)", buffer)


def wait_for_other_loads(conn):
    """Only one load runs at a time. The lock is released when the connection closes."""
    with conn, conn.cursor() as cur:
        cur.execute("SELECT pg_advisory_lock(hashtext('flights.load'))")


def build_flights(conn, source_month):
    """Check one staged month and move the good rows into flight_history.

    Returns (loaded rows, rejected rows). Fails if any staged row is unaccounted for.
    """
    with conn, conn.cursor() as cur:
        cur.execute((ROOT / "sql" / "04_load_flights.sql").read_text(), {"month": source_month})
        loaded = cur.rowcount  # the last statement is the insert into flight_history
        cur.execute("SELECT count(*) FROM rejected_flight WHERE source_month = %s", (source_month,))
        rejected = cur.fetchone()[0]
        cur.execute("SELECT count(*) FROM staging_flight WHERE source_month = %s", (source_month,))
        staged = cur.fetchone()[0]
        if loaded + rejected != staged:
            raise RuntimeError(f"{staged} rows staged, but {loaded} loaded + {rejected} rejected")
    return loaded, rejected


def create_tables(conn):
    with conn, conn.cursor() as cur:
        for name in ("01_staging.sql", "03_tables.sql", "06_connections.sql", "07_indexes.sql",
                     "10_waiting.sql"):
            cur.execute((ROOT / "sql" / name).read_text())


def main():
    parser = argparse.ArgumentParser(description="Load one month of BTS flights.")
    parser.add_argument("year", type=int)
    parser.add_argument("month", type=int, choices=range(1, 13), metavar="month")
    args = parser.parse_args()

    zip_path = download(args.year, args.month)
    conn = connect()
    try:
        wait_for_other_loads(conn)
        create_tables(conn)
        load_time_zones(conn)
        month = date(args.year, args.month, 1)
        source, _ = load_month(conn, zip_path, month)
        loaded, rejected = build_flights(conn, month)
    finally:
        conn.close()
    print(f"{args.year}-{args.month:02d}: {source:,} rows in the source file, "
          f"{loaded:,} loaded, {rejected:,} rejected")


if __name__ == "__main__":
    main()
