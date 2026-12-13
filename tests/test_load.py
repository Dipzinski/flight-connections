import csv
import io
import zipfile
from datetime import date

import pytest

from flights.load import COLUMNS, load_month, load_time_zones

SEPTEMBER = date(2026, 9, 1)

FLIGHT = {
    "FlightDate": "2026-09-09", "Reporting_Airline": "UA", "Tail_Number": "N12345",
    "Flight_Number_Reporting_Airline": "100", "Origin": "ORD", "OriginCityName": "Chicago, IL",
    "OriginState": "IL", "Dest": "DEN", "DestCityName": "Denver, CO", "DestState": "CO",
    "CRSDepTime": "0005", "DepDelay": "-3.00", "CRSArrTime": "0140", "CRSElapsedTime": "155.00",
    "ArrDelay": "-10.00", "Cancelled": "0.00", "Diverted": "0.00", "Distance": "888.00",
    "LateAircraftDelay": "",
}


def make_zip(path, rows, header=None):
    header = header or ["Year", *COLUMNS]  # an extra column, like the real file
    text = io.StringIO(newline="")
    writer = csv.DictWriter(text, header, extrasaction="ignore", restval="2026")
    writer.writeheader()
    writer.writerows(rows)
    with zipfile.ZipFile(path, "w") as archive:
        archive.writestr("readme.html", "not data")
        archive.writestr("flights.csv", text.getvalue())
    return path


def fetch(conn, sql):
    with conn.cursor() as cur:
        cur.execute(sql)
        return cur.fetchall()


def test_every_source_row_is_staged_and_logged(conn, tmp_path):
    path = make_zip(tmp_path / "a.zip", [FLIGHT] * 3)
    assert load_month(conn, path, SEPTEMBER) == (3, 3)
    assert fetch(conn, "SELECT source_rows, staged_rows FROM load_log") == [(3, 3)]
    assert fetch(conn, "SELECT source_line FROM staging_flight ORDER BY 1") == [(2,), (3,), (4,)]


def test_values_land_in_the_right_columns_unchanged(conn, tmp_path):
    load_month(conn, make_zip(tmp_path / "a.zip", [FLIGHT]), SEPTEMBER)
    names = ", ".join(COLUMNS.values())
    expected = tuple(FLIGHT[c] or None for c in COLUMNS)
    assert fetch(conn, f"SELECT {names} FROM staging_flight") == [expected]


def test_blank_delay_is_null_not_zero(conn, tmp_path):
    cancelled = {**FLIGHT, "Cancelled": "1.00", "DepDelay": "", "ArrDelay": ""}
    load_month(conn, make_zip(tmp_path / "a.zip", [cancelled]), SEPTEMBER)
    assert fetch(conn, "SELECT dep_delay, arr_delay FROM staging_flight") == [(None, None)]


def test_loading_a_month_twice_replaces_it(conn, tmp_path):
    load_month(conn, make_zip(tmp_path / "a.zip", [FLIGHT] * 5), SEPTEMBER)
    load_month(conn, make_zip(tmp_path / "b.zip", [FLIGHT] * 2), SEPTEMBER)
    assert fetch(conn, "SELECT count(*) FROM staging_flight") == [(2,)]
    assert fetch(conn, "SELECT source_rows FROM load_log") == [(2,)]


def test_missing_column_is_refused_and_old_data_kept(conn, tmp_path):
    load_month(conn, make_zip(tmp_path / "a.zip", [FLIGHT]), SEPTEMBER)
    bad = make_zip(tmp_path / "b.zip", [FLIGHT], [c for c in COLUMNS if c != "ArrDelay"])
    with pytest.raises(ValueError, match="ArrDelay"):
        load_month(conn, bad, SEPTEMBER)
    assert fetch(conn, "SELECT count(*) FROM staging_flight") == [(1,)]


def test_time_zones_include_ohare(conn):
    load_time_zones(conn)
    rows = fetch(conn, "SELECT time_zone FROM staging_airport_timezone WHERE iata_code = 'ORD'")
    assert rows == [("America/Chicago",)]
