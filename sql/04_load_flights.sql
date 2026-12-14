-- Move one month from staging into flight_history. Run by flights/load.py.
-- Each row gets the first reason it fails, or NULL if it's good.
-- CASE checks in order, so nothing is converted until its text is known to be valid.

CREATE TEMP TABLE checked ON COMMIT DROP AS
WITH with_zones AS (
    SELECT s.*, o.time_zone AS origin_zone, d.time_zone AS dest_zone,
           row_number() OVER (PARTITION BY s.airline, s.flight_number, s.flight_date, s.origin
                              ORDER BY s.source_line) AS copy_number
    FROM staging_flight s
    LEFT JOIN staging_airport_timezone o ON o.iata_code = s.origin
    LEFT JOIN staging_airport_timezone d ON d.iata_code = s.dest
    WHERE s.source_month = %(month)s
)
SELECT w.*,
       CASE
           WHEN (pg_input_is_valid(flight_date, 'date')
                 AND flight_number ~ '^[0-9]{1,5}$'
                 AND sched_dep_time ~ '^([01][0-9]|2[0-3])[0-5][0-9]$'
                 AND sched_arr_time ~ '^([01][0-9]|2[0-4])[0-5][0-9]$'
                 AND sched_elapsed ~ '^[0-9]+(\.0+)?$'
                 AND coalesce(dep_delay, '0') ~ '^-?[0-9]+(\.0+)?$'
                 AND coalesce(arr_delay, '0') ~ '^-?[0-9]+(\.0+)?$'
                 AND cancelled IN ('0.00', '1.00')
                 AND diverted IN ('0.00', '1.00')) IS NOT TRUE
               THEN 'missing or unreadable value'
           WHEN date_trunc('month', flight_date::date) <> source_month
               THEN 'date outside the month'
           WHEN NOT EXISTS (SELECT FROM airline a WHERE a.air_id = w.airline)
               THEN 'unknown airline'
           WHEN origin_zone IS NULL OR dest_zone IS NULL
               THEN 'airport has no time zone'
           WHEN origin = dest
               THEN 'same departure and arrival airport'
           WHEN sched_elapsed::numeric = 0
               THEN 'flight takes no time'
           WHEN cancelled = '1.00' AND diverted = '1.00'
               THEN 'both cancelled and diverted'
           WHEN (arr_delay IS NULL) <> (cancelled = '1.00' OR diverted = '1.00')
                OR (dep_delay IS NULL AND cancelled = '0.00')
               THEN 'delay does not fit what happened'
           -- departure + flight time, through both time zones, should give the published arrival
           WHEN to_char(((flight_date || ' ' || left(sched_dep_time, 2) || ':' || right(sched_dep_time, 2))::timestamp
                          AT TIME ZONE origin_zone
                         + sched_elapsed::numeric * interval '1 minute') AT TIME ZONE dest_zone, 'HH24MI')
                <> replace(sched_arr_time, '2400', '0000')
               THEN 'flight time disagrees with arrival time'
           WHEN copy_number > 1
               THEN 'duplicate flight'
       END AS reason
FROM with_zones w;

DELETE FROM flight_history
WHERE flight_date >= %(month)s AND flight_date < %(month)s + interval '1 month';

DELETE FROM rejected_flight WHERE source_month = %(month)s;

INSERT INTO rejected_flight (source_month, source_line, reason)
SELECT source_month, source_line, reason FROM checked WHERE reason IS NOT NULL;

INSERT INTO airport (iata_code, name, city, state, time_zone)
SELECT DISTINCT ON (a.code) a.code, z.name, regexp_replace(a.city, ', [A-Z]{2}$', ''), a.state, z.time_zone
FROM (SELECT origin AS code, origin_city AS city, origin_state AS state FROM checked WHERE reason IS NULL
      UNION
      SELECT dest, dest_city, dest_state FROM checked WHERE reason IS NULL) a
JOIN staging_airport_timezone z ON z.iata_code = a.code
ORDER BY a.code, a.city
ON CONFLICT (iata_code) DO NOTHING;

INSERT INTO flight_history (air_id, flight_number, flight_date, departure_airport, arrival_airport,
                            scheduled_departure, scheduled_arrival, departure_delay, arrival_delay,
                            cancelled, diverted, tail_number)
SELECT airline, flight_number::int, flight_date::date, origin, dest,
       departs, departs + sched_elapsed::numeric * interval '1 minute',
       dep_delay::numeric::int, arr_delay::numeric::int,
       cancelled = '1.00', diverted = '1.00', tail_number
FROM checked
CROSS JOIN LATERAL (
    SELECT (flight_date || ' ' || left(sched_dep_time, 2) || ':' || right(sched_dep_time, 2))::timestamp
               AT TIME ZONE origin_zone AS departs
) t
WHERE reason IS NULL;
