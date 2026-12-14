-- Is every source row accounted for?
--   psql -f sql/05_load_report.sql

\echo '== Source rows = loaded + rejected'
SELECT l.source_month, l.source_rows, f.loaded, r.rejected,
       l.source_rows - f.loaded - r.rejected AS unaccounted
FROM load_log l
CROSS JOIN LATERAL (SELECT count(*) AS loaded FROM flight_history
                    WHERE flight_date >= l.source_month
                      AND flight_date < l.source_month + interval '1 month') f
CROSS JOIN LATERAL (SELECT count(*) AS rejected FROM rejected_flight
                    WHERE source_month = l.source_month) r
ORDER BY l.source_month;

\echo '== Why rows were rejected'
SELECT reason, count(*) AS rows FROM rejected_flight GROUP BY reason ORDER BY rows DESC;

\echo '== Rejected rows'
SELECT s.flight_date, s.airline, s.flight_number, s.origin, s.dest,
       s.sched_dep_time, s.sched_arr_time, s.sched_elapsed, r.reason
FROM rejected_flight r JOIN staging_flight s USING (source_month, source_line)
ORDER BY r.source_month, r.source_line LIMIT 20;

\echo '== What happened to the loaded flights'
SELECT CASE WHEN cancelled THEN 'cancelled' WHEN diverted THEN 'diverted' ELSE 'arrived' END AS outcome,
       count(*) AS flights, round(avg(arrival_delay), 1) AS avg_arrival_delay
FROM flight_history GROUP BY 1 ORDER BY 2 DESC;
