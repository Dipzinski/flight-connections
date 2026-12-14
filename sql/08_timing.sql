-- The same three searches without and then with the indexes in 07_indexes.sql.
-- Each runs twice and the second is the one to read, so both sides start with the data in memory.
--   psql -f sql/08_timing.sql

\set one_arrival 'SELECT out_number, to_airport, layover, outcome FROM ohare_connection WHERE air_id = \'UA\' AND in_number = 215 AND in_date = \'2026-09-09\' ORDER BY layover'
\set one_day 'SELECT outcome, count(*) FROM ohare_connection WHERE air_id = \'UA\' AND scheduled_arrival >= \'2026-09-09 00:00 America/Chicago\' AND scheduled_arrival < \'2026-09-10 00:00 America/Chicago\' GROUP BY outcome'
\set all_flights 'SELECT air_id, outcome, count(*) FROM ohare_connection GROUP BY air_id, outcome'

SET random_page_cost = 1.1;  -- same SSD setting the app uses, for both sides
SELECT count(*) AS flights, min(flight_date) AS first_day, max(flight_date) AS last_day FROM flight_history;
ANALYZE flight_history;

BEGIN;
DROP INDEX IF EXISTS flight_arrivals_idx, flight_departures_idx;
\echo '==== BEFORE: one arriving flight'
:one_arrival \g /dev/null
EXPLAIN (ANALYZE, COSTS OFF) :one_arrival;
\echo '==== BEFORE: one airline, one day'
:one_day \g /dev/null
EXPLAIN (ANALYZE, COSTS OFF) :one_day;
\echo '==== BEFORE: every airline, every day'
:all_flights \g /dev/null
EXPLAIN (ANALYZE, COSTS OFF) :all_flights;
ROLLBACK;

\i sql/07_indexes.sql
ANALYZE flight_history;
\echo '==== AFTER: one arriving flight'
:one_arrival \g /dev/null
EXPLAIN (ANALYZE, COSTS OFF) :one_arrival;
\echo '==== AFTER: one airline, one day'
:one_day \g /dev/null
EXPLAIN (ANALYZE, COSTS OFF) :one_day;
\echo '==== AFTER: every airline, every day'
:all_flights \g /dev/null
EXPLAIN (ANALYZE, COSTS OFF) :all_flights;
