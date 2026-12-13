-- Staging: the BTS file exactly as it arrived, every column as text.
-- Nothing is converted or rejected here, so a bad value can't stop a load.
-- A blank in the file is stored as NULL, never as 0.

CREATE TABLE IF NOT EXISTS staging_flight (
    source_month        DATE NOT NULL,  -- first day of the month the file covers
    source_line         INT  NOT NULL,  -- line in the CSV (the header is line 1)
    flight_date         TEXT,
    airline             TEXT,
    flight_number       TEXT,
    tail_number         TEXT,
    origin              TEXT,
    origin_city         TEXT,
    origin_state        TEXT,
    dest                TEXT,
    dest_city           TEXT,
    dest_state          TEXT,
    sched_dep_time      TEXT,           -- local time at the origin, hhmm
    dep_delay           TEXT,           -- minutes, negative = early
    sched_arr_time      TEXT,           -- local time at the destination, hhmm
    sched_elapsed       TEXT,           -- minutes
    arr_delay           TEXT,           -- minutes, negative = early
    cancelled           TEXT,
    diverted            TEXT,
    distance            TEXT,           -- miles
    late_aircraft_delay TEXT,           -- minutes
    PRIMARY KEY (source_month, source_line)
);

-- BTS doesn't give time zones. These come from the airportsdata package.
CREATE TABLE IF NOT EXISTS staging_airport_timezone (
    iata_code CHAR(3) PRIMARY KEY,
    name      TEXT NOT NULL,
    time_zone TEXT NOT NULL
);

-- One row per loaded file, so row counts can be checked later.
CREATE TABLE IF NOT EXISTS load_log (
    source_month DATE PRIMARY KEY,
    source_rows  INT NOT NULL,
    staged_rows  INT NOT NULL,
    loaded_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);
