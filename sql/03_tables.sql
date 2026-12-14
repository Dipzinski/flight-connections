-- The clean tables. Only rows that pass every check in 04_load_flights.sql get in here.

CREATE TABLE IF NOT EXISTS airline (
    air_id CHAR(2) PRIMARY KEY CHECK (length(air_id) = 2),
    name   TEXT NOT NULL
);

-- BTS gives codes, not names.
INSERT INTO airline (air_id, name) VALUES
    ('9E', 'Endeavor Air'),
    ('AA', 'American Airlines'),
    ('AS', 'Alaska Airlines'),
    ('B6', 'JetBlue Airways'),
    ('DL', 'Delta Air Lines'),
    ('F9', 'Frontier Airlines'),
    ('G4', 'Allegiant Air'),
    ('HA', 'Hawaiian Airlines'),
    ('MQ', 'Envoy Air'),
    ('NK', 'Spirit Airlines'),
    ('OH', 'PSA Airlines'),
    ('OO', 'SkyWest Airlines'),
    ('UA', 'United Airlines'),
    ('WN', 'Southwest Airlines'),
    ('YX', 'Republic Airways')
ON CONFLICT (air_id) DO NOTHING;

CREATE TABLE IF NOT EXISTS airport (
    iata_code CHAR(3) PRIMARY KEY CHECK (length(iata_code) = 3),
    name      TEXT NOT NULL,
    city      TEXT NOT NULL,
    state     CHAR(2) NOT NULL,
    time_zone TEXT NOT NULL
);

-- One row per flight leg that was scheduled, including ones that never flew.
-- The departure airport is in the key because one flight number can fly several
-- legs in a day: UA 574 went ORD-LAS, LAS-SFO and SFO-PHX on 2026-09-09.
CREATE TABLE IF NOT EXISTS flight_history (
    air_id              CHAR(2) NOT NULL REFERENCES airline (air_id),
    flight_number       INT NOT NULL,
    flight_date         DATE NOT NULL,         -- local date at the departure airport
    departure_airport   CHAR(3) NOT NULL REFERENCES airport (iata_code),
    arrival_airport     CHAR(3) NOT NULL REFERENCES airport (iata_code),
    scheduled_departure TIMESTAMPTZ NOT NULL,  -- a moment in time, so zones compare correctly
    scheduled_arrival   TIMESTAMPTZ NOT NULL,
    departure_delay     INT,                   -- minutes, negative = early, NULL = never left
    arrival_delay       INT,                   -- NULL = never reached the planned airport
    cancelled           BOOLEAN NOT NULL,
    diverted            BOOLEAN NOT NULL,
    tail_number         VARCHAR(6),            -- the plane; blank for some cancelled flights
    PRIMARY KEY (air_id, flight_number, flight_date, departure_airport),
    CHECK (departure_airport <> arrival_airport),
    CHECK (scheduled_arrival > scheduled_departure),
    CHECK (NOT (cancelled AND diverted)),
    -- an arrival delay is missing exactly when the flight was cancelled or diverted
    CHECK ((arrival_delay IS NULL) = (cancelled OR diverted)),
    CHECK (departure_delay IS NOT NULL OR cancelled)
);

-- Every source row that didn't make it into flight_history, and the first reason why.
CREATE TABLE IF NOT EXISTS rejected_flight (
    source_month DATE NOT NULL,
    source_line  INT NOT NULL,
    reason       TEXT NOT NULL,
    PRIMARY KEY (source_month, source_line),
    FOREIGN KEY (source_month, source_line) REFERENCES staging_flight ON DELETE CASCADE
);
