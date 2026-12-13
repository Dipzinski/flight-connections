-- Extra flights for testing search. Run after the schema and sample data.
-- On 2026-12-20 you can go PHL -> SEA direct, or PHL -> ORD -> SEA.
-- UA 601 has 1 first class seat and it is taken, so first class is full on it.
-- UA 602 leaves ORD before AE 501 lands, so it should NOT show up as a connection.
-- AF 801 is fully booked so it should never show up.
-- UA 702 is the return flight SEA -> PHL on 2026-12-22.
INSERT INTO flight VALUES
 ('AE', 501, '2026-12-20', 'PHL', 'ORD', '2026-12-20 08:00', '2026-12-20 10:00', 10, 100),
 ('UA', 601, '2026-12-20', 'ORD', 'SEA', '2026-12-20 11:00', '2026-12-20 14:00', 1, 100),
 ('UA', 602, '2026-12-20', 'ORD', 'SEA', '2026-12-20 09:00', '2026-12-20 12:00', 10, 100),
 ('UA', 701, '2026-12-20', 'PHL', 'SEA', '2026-12-20 07:00', '2026-12-20 12:00', 10, 100),
 ('AE', 502, '2026-12-20', 'ORD', 'PHL', '2026-12-20 10:30', '2026-12-20 12:30', 10, 100),
 ('AF', 801, '2026-12-20', 'PHL', 'CDG', '2026-12-20 18:00', '2026-12-21 07:00', 0, 1),
 ('UA', 702, '2026-12-22', 'SEA', 'PHL', '2026-12-22 09:00', '2026-12-22 17:00', 10, 100);

INSERT INTO price VALUES
 ('AE', 501, '2026-12-20', 'Economy', 100), ('AE', 501, '2026-12-20', 'First', 300),
 ('UA', 601, '2026-12-20', 'Economy', 150), ('UA', 601, '2026-12-20', 'First', 500),
 ('UA', 602, '2026-12-20', 'Economy', 120), ('UA', 602, '2026-12-20', 'First', 400),
 ('UA', 701, '2026-12-20', 'Economy', 400), ('UA', 701, '2026-12-20', 'First', 900),
 ('AE', 502, '2026-12-20', 'Economy', 90),  ('AE', 502, '2026-12-20', 'First', 250),
 ('AF', 801, '2026-12-20', 'Economy', 700), ('AF', 801, '2026-12-20', 'First', 2000),
 ('UA', 702, '2026-12-22', 'Economy', 380), ('UA', 702, '2026-12-22', 'First', 850);

INSERT INTO ticket VALUES
 ('UA', 601, '2026-12-20', 'F1', 2, '4111222233334444', 'First'),
 ('AF', 801, '2026-12-20', 'E1', 2, '4111222233334444', 'Economy');
