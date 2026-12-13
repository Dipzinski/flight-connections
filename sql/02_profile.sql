-- What's actually in staging. Read-only: run it before designing or changing tables.
--   psql -f sql/02_profile.sql

\echo '== Source rows vs. staged rows'
SELECT source_month, source_rows, staged_rows FROM load_log ORDER BY source_month;

\echo '== Size'
SELECT count(*) AS rows, min(flight_date) AS first_day, max(flight_date) AS last_day,
       count(DISTINCT airline) AS airlines,
       count(DISTINCT origin) AS origins, count(DISTINCT dest) AS dests
FROM staging_flight;

\echo '== Rows that share a key with another row, for three possible keys'
SELECT 1 AS option, 'airline, number, date' AS key, coalesce(sum(n), 0) AS rows_sharing_key
FROM (SELECT count(*) AS n FROM staging_flight
      GROUP BY airline, flight_number, flight_date HAVING count(*) > 1) d
UNION ALL
SELECT 2, 'airline, number, date, origin', coalesce(sum(n), 0)
FROM (SELECT count(*) AS n FROM staging_flight
      GROUP BY airline, flight_number, flight_date, origin HAVING count(*) > 1) d
UNION ALL
SELECT 3, 'airline, number, date, origin, scheduled departure', coalesce(sum(n), 0)
FROM (SELECT count(*) AS n FROM staging_flight
      GROUP BY airline, flight_number, flight_date, origin, sched_dep_time HAVING count(*) > 1) d
ORDER BY option;

\echo '== Blanks'
SELECT count(*) FILTER (WHERE tail_number IS NULL) AS tail_number,
       count(*) FILTER (WHERE sched_dep_time IS NULL) AS sched_dep_time,
       count(*) FILTER (WHERE sched_arr_time IS NULL) AS sched_arr_time,
       count(*) FILTER (WHERE sched_elapsed IS NULL) AS sched_elapsed,
       count(*) FILTER (WHERE dep_delay IS NULL) AS dep_delay,
       count(*) FILTER (WHERE arr_delay IS NULL) AS arr_delay,
       count(*) FILTER (WHERE late_aircraft_delay IS NULL) AS late_aircraft_delay
FROM staging_flight;

\echo '== Blank delays by what happened to the flight'
SELECT cancelled, diverted, count(*) AS flights,
       count(*) FILTER (WHERE dep_delay IS NULL) AS no_dep_delay,
       count(*) FILTER (WHERE arr_delay IS NULL) AS no_arr_delay
FROM staging_flight GROUP BY 1, 2 ORDER BY 3 DESC;

\echo '== Ranges'
SELECT min(flight_number::int) AS min_number, max(flight_number::int) AS max_number,
       min(sched_dep_time) AS min_dep, max(sched_dep_time) AS max_dep,
       min(sched_arr_time) AS min_arr, max(sched_arr_time) AS max_arr,
       min(sched_elapsed::numeric) AS min_elapsed, max(sched_elapsed::numeric) AS max_elapsed,
       min(dep_delay::numeric) AS min_dep_delay, max(dep_delay::numeric) AS max_dep_delay,
       max(distance::numeric) AS max_distance
FROM staging_flight;

\echo '== Airports in the data with no time zone'
SELECT a.code, count(*) AS flights
FROM (SELECT origin AS code FROM staging_flight UNION ALL SELECT dest FROM staging_flight) a
LEFT JOIN staging_airport_timezone z ON z.iata_code = a.code
WHERE z.iata_code IS NULL
GROUP BY a.code ORDER BY 2 DESC;

\echo '== Does departure + elapsed time, through time zones, match the published arrival time?'
WITH t AS (
    SELECT f.*,
           ((f.flight_date::date
             + make_interval(hours => left(lpad(f.sched_dep_time, 4, '0'), 2)::int,
                             mins => right(f.sched_dep_time, 2)::int))
            AT TIME ZONE o.time_zone
            + make_interval(mins => f.sched_elapsed::numeric::int)) AT TIME ZONE d.time_zone
               AS arrival_local
    FROM staging_flight f
    JOIN staging_airport_timezone o ON o.iata_code = f.origin
    JOIN staging_airport_timezone d ON d.iata_code = f.dest
)
SELECT count(*) AS checked,
       count(*) FILTER (WHERE to_char(arrival_local, 'HH24MI') = replace(sched_arr_time, '2400', '0000'))
           AS match,
       count(*) FILTER (WHERE to_char(arrival_local, 'HH24MI') <> replace(sched_arr_time, '2400', '0000'))
           AS differ,
       count(*) FILTER (WHERE arrival_local::date > flight_date::date) AS land_next_day
FROM t;

\echo '== O''Hare'
SELECT count(*) FILTER (WHERE dest = 'ORD') AS arrivals,
       count(*) FILTER (WHERE origin = 'ORD') AS departures
FROM staging_flight;
