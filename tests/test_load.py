import csv
import io
import zipfile
from datetime import date, datetime, timezone

import pytest

from flights import load
from flights.load import COLUMNS, build_flights, load_month, load_time_zones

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


def test_old_palm_beach_code_still_has_a_time_zone(conn):
    load_time_zones(conn)
    assert fetch(conn, "SELECT time_zone FROM staging_airport_timezone WHERE iata_code = 'PBI'") == [
        ("America/New_York",)]


def test_web_page_sent_instead_of_a_zip_is_not_kept(tmp_path, monkeypatch):
    page = tmp_path / "maintenance.html"
    page.write_text("<html>The site is down for maintenance</html>")
    monkeypatch.setattr(load, "URL", page.as_uri())
    monkeypatch.setattr(load, "RAW", tmp_path / "raw")
    with pytest.raises(IOError, match="not a zip"):
        load.download(2026, 8)
    assert not (tmp_path / "raw" / "2026_08.zip").exists()


def build(conn, tmp_path, rows, month=SEPTEMBER):
    load_time_zones(conn)
    load_month(conn, make_zip(tmp_path / "flights.zip", rows), month)
    return build_flights(conn, month)


def utc(*parts):
    return datetime(*parts, tzinfo=timezone.utc)


TIMES = "SELECT scheduled_departure, scheduled_arrival FROM flight_history"


def test_local_times_become_moments_in_time(conn, tmp_path):
    # 00:05 in Chicago is 05:05 UTC, and Denver is an hour behind Chicago
    assert build(conn, tmp_path, [FLIGHT]) == (1, 0)
    assert fetch(conn, TIMES) == [(utc(2026, 9, 9, 5, 5), utc(2026, 9, 9, 7, 40))]


def test_flight_landing_after_midnight(conn, tmp_path):
    red_eye = {**FLIGHT, "Dest": "LGA", "CRSDepTime": "2300", "CRSArrTime": "0205",
               "CRSElapsedTime": "125.00"}
    assert build(conn, tmp_path, [red_eye]) == (1, 0)
    assert fetch(conn, TIMES) == [(utc(2026, 9, 10, 4, 0), utc(2026, 9, 10, 6, 5))]


def test_flight_in_the_air_when_the_clocks_change(conn, tmp_path):
    flight = {**FLIGHT, "FlightDate": "2026-11-01", "CRSDepTime": "0030", "CRSArrTime": "0105"}
    assert build(conn, tmp_path, [flight], date(2026, 11, 1)) == (1, 0)
    assert fetch(conn, TIMES) == [(utc(2026, 11, 1, 5, 30), utc(2026, 11, 1, 8, 5))]


def test_one_flight_number_can_fly_two_legs_in_a_day(conn, tmp_path):
    second_leg = {**FLIGHT, "Origin": "DEN", "Dest": "ORD", "CRSDepTime": "0900",
                  "CRSArrTime": "1235"}
    assert build(conn, tmp_path, [FLIGHT, second_leg]) == (2, 0)


def test_cancelled_flight_is_kept_with_no_delay(conn, tmp_path):
    cancelled = {**FLIGHT, "Cancelled": "1.00", "DepDelay": "", "ArrDelay": ""}
    assert build(conn, tmp_path, [cancelled]) == (1, 0)
    rows = fetch(conn, "SELECT cancelled, departure_delay, arrival_delay FROM flight_history")
    assert rows == [(True, None, None)]


@pytest.mark.parametrize("change, reason", [
    ({"CRSDepTime": ""}, "missing or unreadable value"),
    ({"CRSDepTime": "0975"}, "missing or unreadable value"),
    ({"FlightDate": "2026-02-31"}, "missing or unreadable value"),
    ({"FlightDate": "2026-08-31"}, "date outside the month"),
    ({"Reporting_Airline": "ZZ"}, "unknown airline"),
    ({"Dest": "QQQ"}, "airport has no time zone"),
    ({"Dest": "ORD"}, "same departure and arrival airport"),
    ({"CRSElapsedTime": "0.00"}, "flight takes no time"),
    ({"Cancelled": "1.00", "Diverted": "1.00"}, "both cancelled and diverted"),
    ({"ArrDelay": ""}, "delay does not fit what happened"),
    ({"Cancelled": "1.00"}, "delay does not fit what happened"),
    ({"CRSElapsedTime": "43.00"}, "flight time disagrees with arrival time"),
    ({}, "duplicate flight"),
])
def test_bad_row_is_rejected_with_a_reason(conn, tmp_path, change, reason):
    # the good row still loads; the bad one is line 3 of the file
    assert build(conn, tmp_path, [FLIGHT, {**FLIGHT, **change}]) == (1, 1)
    assert fetch(conn, "SELECT source_line, reason FROM rejected_flight") == [(3, reason)]


def test_building_twice_gives_the_same_result(conn, tmp_path):
    bad = {**FLIGHT, "Dest": "QQQ"}
    assert build(conn, tmp_path, [FLIGHT, bad]) == (1, 1)
    assert build(conn, tmp_path, [FLIGHT, bad]) == (1, 1)
    assert fetch(conn, "SELECT count(*) FROM flight_history") == [(1,)]
