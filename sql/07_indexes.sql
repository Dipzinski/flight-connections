-- For finding connections: who lands at an airport when, and who leaves it when.
CREATE INDEX IF NOT EXISTS flight_arrivals_idx
    ON flight_history (arrival_airport, air_id, scheduled_arrival);
CREATE INDEX IF NOT EXISTS flight_departures_idx
    ON flight_history (departure_airport, air_id, scheduled_departure);
