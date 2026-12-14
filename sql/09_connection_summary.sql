-- How often do possible connections at O'Hare fail, and by how much?
-- Connections whose departure was cancelled are counted but left out of the rates.
--   psql -f sql/09_connection_summary.sql

\echo '== All possible connections'
SELECT min(in_date) AS first_day, max(in_date) AS last_day, count(*) AS connections,
       count(*) FILTER (WHERE outcome = 'made') AS made,
       count(*) FILTER (WHERE outcome = 'missed') AS missed,
       count(*) FILTER (WHERE outcome = 'never arrived') AS never_arrived,
       count(*) FILTER (WHERE outcome = 'departure cancelled') AS departure_cancelled
FROM ohare_connection;

\echo '== By layover'
SELECT CASE WHEN layover < 60 THEN '45-59 min' WHEN layover < 90 THEN '60-89 min'
            WHEN layover < 120 THEN '90-119 min' ELSE '2-4 hours' END AS scheduled_layover,
       count(*) AS connections,
       round(100.0 * count(*) FILTER (WHERE outcome = 'missed') / count(*), 1) AS pct_missed,
       round(100.0 * count(*) FILTER (WHERE outcome = 'never arrived') / count(*), 1) AS pct_never_arrived
FROM ohare_connection WHERE outcome <> 'departure cancelled'
GROUP BY 1 ORDER BY min(layover);

\echo '== By airline, layovers under 2 hours'
SELECT a.name AS airline, count(*) AS connections,
       round(100.0 * count(*) FILTER (WHERE outcome = 'missed') / count(*), 1) AS pct_missed,
       round(100.0 * count(*) FILTER (WHERE outcome = 'never arrived') / count(*), 1) AS pct_never_arrived
FROM ohare_connection JOIN airline a USING (air_id)
WHERE outcome <> 'departure cancelled' AND layover < 120
GROUP BY 1 ORDER BY 2 DESC;

\echo '== How many minutes short were the missed ones?'
SELECT CASE WHEN minutes_short <= 5 THEN '1-5' WHEN minutes_short <= 10 THEN '6-10'
            WHEN minutes_short <= 15 THEN '11-15' WHEN minutes_short <= 30 THEN '16-30'
            ELSE 'over 30' END AS minutes_short,
       count(*) AS connections,
       round(100.0 * count(*) / sum(count(*)) OVER (), 1) AS pct_of_missed
FROM ohare_connection WHERE outcome = 'missed'
GROUP BY 1 ORDER BY min(ohare_connection.minutes_short);
