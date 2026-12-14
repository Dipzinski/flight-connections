-- Compare waiting rules at O'Hare over a range of dates.
-- The rule is built on October to June. Don't run this on July to September until it's final.
--   psql -v first=2025-10-01 -v last=2026-06-30 -f sql/11_waiting_summary.sql

\echo '== Never wait'
SELECT count(DISTINCT (air_id, out_number, out_date)) AS departures_with_connections,
       count(*) FILTER (WHERE outcome = 'missed') AS missed_connections
FROM ohare_connection WHERE out_date BETWEEN :'first' AND :'last';

-- on_time_lost: arrivals that were under 15 minutes late and wouldn't be after the wait,
--   if the pilot makes up none of it.
-- saved_per_minute: minutes a saved passenger doesn't spend waiting for the next flight, for
--   each minute a plane is held. Waiting pays off when the number of people on board, divided
--   by the number making each connection, is lower than this.
\echo '== Wait for up to this many minutes'
SELECT max_wait, count(*) AS flights_held, sum(connections_saved) AS connections_saved,
       round(avg(minutes_held), 1) AS avg_minutes_held,
       count(*) FILTER (WHERE arrival_delay < 15 AND arrival_delay + minutes_held >= 15) AS on_time_lost,
       round(1.0 * sum(connections_saved * next_flight)
             / sum(minutes_held) FILTER (WHERE next_flight IS NOT NULL)) AS saved_per_minute
FROM ohare_wait WHERE out_date BETWEEN :'first' AND :'last'
GROUP BY max_wait ORDER BY max_wait;
