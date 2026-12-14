-- Every pair of flights a passenger could connect between at O'Hare: an arrival, and a
-- departure on the same airline scheduled 45 minutes to 4 hours later.
-- These are possible connections. BTS doesn't say how many people were on each one.
--
-- A passenger needs 30 minutes from gate arrival to gate departure: an assumption
-- that covers the walk and the doors closing early. The airline is the one flying the
-- plane, so a United Express flight doesn't connect to a United one yet.

CREATE OR REPLACE VIEW ohare_connection AS
SELECT c.*,
       CASE
           WHEN departure_cancelled THEN 'departure cancelled'  -- no plane to miss or to hold
           WHEN arrival_failed THEN 'never arrived'             -- cancelled or diverted, waiting can't help
           WHEN minutes_short > 0 THEN 'missed'
           ELSE 'made'
       END AS outcome
FROM (
    SELECT i.air_id,
           i.flight_number AS in_number, i.flight_date AS in_date, i.departure_airport AS from_airport,
           o.flight_number AS out_number, o.flight_date AS out_date, o.arrival_airport AS to_airport,
           i.scheduled_arrival, o.scheduled_departure,
           (extract(epoch FROM o.scheduled_departure - i.scheduled_arrival) / 60)::int AS layover,
           -- how much longer the departure would have had to wait; 0 or less means they made it
           (extract(epoch FROM i.scheduled_arrival - o.scheduled_departure) / 60)::int
               + i.arrival_delay + 30 - o.departure_delay AS minutes_short,
           i.cancelled OR i.diverted AS arrival_failed,
           o.cancelled AS departure_cancelled
    FROM flight_history i
    JOIN flight_history o
      ON o.departure_airport = i.arrival_airport
     AND o.air_id = i.air_id
     AND o.scheduled_departure BETWEEN i.scheduled_arrival + interval '45 minutes'
                                   AND i.scheduled_arrival + interval '4 hours'
    WHERE i.arrival_airport = 'ORD'
      AND o.arrival_airport <> i.departure_airport        -- nobody flies in just to fly back
      AND (o.tail_number = i.tail_number) IS NOT TRUE     -- can't miss the plane you're sitting in
) c;
