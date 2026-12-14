from datetime import datetime, timedelta

import pytest

from test_load import FLIGHT, build, fetch

# Lands at O'Hare at 10:00. Denver is an hour behind Chicago.
ARRIVAL = {**FLIGHT, "Flight_Number_Reporting_Airline": "1", "Tail_Number": "N1",
           "Origin": "DEN", "Dest": "ORD", "CRSDepTime": "0700", "CRSArrTime": "1000",
           "CRSElapsedTime": "120.00", "DepDelay": "0.00", "ArrDelay": "0.00"}


def departure(layover=60, **changes):
    """A flight from O'Hare to LaGuardia that leaves `layover` minutes after ARRIVAL lands."""
    leaves = datetime(2026, 9, 9, 10, 0) + timedelta(minutes=layover)
    lands = leaves + timedelta(minutes=125 + 60)  # New York is an hour ahead
    return {**FLIGHT, "Flight_Number_Reporting_Airline": "2", "Tail_Number": "N2",
            "Origin": "ORD", "Dest": "LGA", "CRSDepTime": f"{leaves:%H%M}",
            "CRSArrTime": f"{lands:%H%M}", "CRSElapsedTime": "125.00",
            "DepDelay": "0.00", "ArrDelay": "0.00", **changes}


def connections(conn, tmp_path, *rows):
    assert build(conn, tmp_path, rows) == (len(rows), 0)
    return fetch(conn, "SELECT layover, minutes_short, outcome FROM ohare_connection")


@pytest.mark.parametrize("arrival_delay, departure_delay, short, outcome", [
    ("0.00", "0.00", -30, "made"),
    ("30.00", "0.00", 0, "made"),     # exactly 30 minutes at the gate is enough
    ("31.00", "0.00", 1, "missed"),
    ("40.00", "10.00", 0, "made"),    # both late by enough to still work
    ("26.00", "-5.00", 1, "missed"),  # the departure left early
])
def test_made_or_missed(conn, tmp_path, arrival_delay, departure_delay, short, outcome):
    rows = {**ARRIVAL, "ArrDelay": arrival_delay}, departure(DepDelay=departure_delay)
    assert connections(conn, tmp_path, *rows) == [(60, short, outcome)]


@pytest.mark.parametrize("layover, found", [(44, 0), (45, 1), (240, 1), (241, 0)])
def test_layover_limits(conn, tmp_path, layover, found):
    assert len(connections(conn, tmp_path, ARRIVAL, departure(layover))) == found


@pytest.mark.parametrize("change", [
    {"Reporting_Airline": "AA"},
    {"Dest": "DEN", "CRSArrTime": "1205"},  # back to where they came from
    {"Tail_Number": "N1"},                  # same plane
])
def test_not_a_connection(conn, tmp_path, change):
    assert connections(conn, tmp_path, ARRIVAL, departure(**change)) == []


CANCELLED = {"Cancelled": "1.00", "DepDelay": "", "ArrDelay": "", "Tail_Number": ""}
DIVERTED = {"Diverted": "1.00", "ArrDelay": ""}


@pytest.mark.parametrize("arrival, leaving, outcome", [
    (CANCELLED, {}, "never arrived"),
    (DIVERTED, {}, "never arrived"),
    ({}, CANCELLED, "departure cancelled"),
    (CANCELLED, CANCELLED, "departure cancelled"),  # both tail numbers blank, still a pair
    ({}, DIVERTED, "made"),                         # it left, so they were on it
])
def test_cancelled_and_diverted(conn, tmp_path, arrival, leaving, outcome):
    rows = connections(conn, tmp_path, {**ARRIVAL, **arrival}, departure(**leaving))
    assert [row[2] for row in rows] == [outcome]
