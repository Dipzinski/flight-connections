import pytest

from test_connections import ARRIVAL, CANCELLED, DIVERTED, departure
from test_load import build, fetch


def waits(conn, tmp_path, *rows):
    """{longest wait allowed: (minutes held, connections saved)}"""
    assert build(conn, tmp_path, rows) == (len(rows), 0)
    return {row[0]: row[1:] for row in fetch(
        conn, "SELECT max_wait, minutes_held, connections_saved FROM ohare_wait")}


def late(minutes, number="1"):
    """An arrival due an hour before the departure. 30 minutes late is still in time."""
    return {**ARRIVAL, "Flight_Number_Reporting_Airline": number, "ArrDelay": f"{minutes}.00"}


@pytest.mark.parametrize("arrival_delay, departure_delay, expected", [
    (30, 0, {}),                                                    # made it, no wait needed
    (35, 0, {5: (5, 1), 10: (5, 1), 15: (5, 1)}),                   # waits 5, never the full 15
    (36, 0, {10: (6, 1), 15: (6, 1)}),                              # 6 is too long for a 5 minute rule
    (46, 0, {}),                                                    # 16 minutes short, too late for any rule
    (40, 4, {10: (6, 1), 15: (6, 1)}),                              # already leaving 4 late, so 6 more
    (40, 12, {}),                                                   # so late already that they made it
    (28, -5, {0: (3, 1), 5: (3, 1), 10: (3, 1), 15: (3, 1)}),       # left early and left them behind
])
def test_how_long_a_flight_waits(conn, tmp_path, arrival_delay, departure_delay, expected):
    leaving = departure(DepDelay=f"{departure_delay}.00")
    assert waits(conn, tmp_path, late(arrival_delay), leaving) == expected


def test_one_wait_can_save_two_connections(conn, tmp_path):
    assert waits(conn, tmp_path, late(35), late(42, "3"), departure()) == {
        5: (5, 1), 10: (5, 1), 15: (12, 2)}


@pytest.mark.parametrize("arrival, leaving", [(DIVERTED, {}), (CANCELLED, {}), ({}, CANCELLED)])
def test_waiting_cannot_fix_a_flight_that_never_came_or_went(conn, tmp_path, arrival, leaving):
    assert waits(conn, tmp_path, {**late(35), **arrival}, departure(**leaving)) == {}


def test_time_until_the_next_flight_to_the_same_place(conn, tmp_path):
    same_minute = departure(60, Flight_Number_Reporting_Airline="4", Tail_Number="N4")
    other_airline = departure(90, Flight_Number_Reporting_Airline="5", Reporting_Airline="AA")
    three_hours_later = departure(240, Flight_Number_Reporting_Airline="6", Tail_Number="N6")
    build(conn, tmp_path, [late(35), departure(), same_minute, other_airline, three_hours_later])
    assert fetch(conn, "SELECT out_number, next_flight FROM ohare_wait WHERE max_wait = 5 "
                       "ORDER BY out_number") == [(2, 180), (4, 180)]


def test_next_flight_is_blank_when_there_is_none(conn, tmp_path):
    build(conn, tmp_path, [late(35), departure()])
    assert fetch(conn, "SELECT DISTINCT next_flight FROM ohare_wait") == [(None,)]
