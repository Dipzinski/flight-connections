-- What each O'Hare departure would have gained and lost by waiting for late connections,
-- if it waited at most 0, 5, 10 or 15 minutes past its scheduled departure.
-- 0 means it only promises not to leave early. Departures that gain nothing aren't listed,
-- so "never wait" is the same as ignoring this view.
--
-- The choice is made 15 minutes before scheduled departure and only counts people who have
-- already landed. That loses nothing: a passenger needs 30 minutes, so anyone a wait of
-- 15 minutes or less can save is at the gate by then.

CREATE OR REPLACE VIEW ohare_wait AS
WITH departure AS (
    SELECT air_id, flight_number, flight_date, departure_delay, arrival_delay,
           -- if you miss it, how long until the airline's next flight to the same place
           (extract(epoch FROM min(scheduled_departure) OVER (
                PARTITION BY air_id, arrival_airport ORDER BY scheduled_departure
                RANGE BETWEEN '1 minute' FOLLOWING AND UNBOUNDED FOLLOWING)
            - scheduled_departure) / 60)::int AS next_flight
    FROM flight_history
    WHERE departure_airport = 'ORD'
)
SELECT c.air_id, c.out_number, c.out_date, r.max_wait,
       max(c.minutes_short) AS minutes_held,  -- on top of any delay the flight already had
       count(*) AS connections_saved,
       d.next_flight,
       d.arrival_delay                        -- without the wait; NULL if it was diverted
FROM ohare_connection c
JOIN departure d ON d.air_id = c.air_id
                AND d.flight_number = c.out_number
                AND d.flight_date = c.out_date
JOIN (VALUES (0), (5), (10), (15)) AS r (max_wait)
  ON c.minutes_short + d.departure_delay <= r.max_wait
WHERE c.outcome = 'missed'
GROUP BY c.air_id, c.out_number, c.out_date, r.max_wait, d.next_flight, d.arrival_delay;
