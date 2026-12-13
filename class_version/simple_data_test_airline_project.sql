INSERT INTO airport (iata_code, name, country, state) VALUES
	('PHL', 'Philadelphia International Airport', 'United States', 'PA'),
	('ORD', 'O''Hare International Airport', 'United States', 'IL'),
	('SEA', 'Seattle-Tacoma International Airport', 'United States', 'WA'),
	('LHR', 'Heathrow Airport', 'United Kingdom', NULL),
	('CDG', 'Charles de Gaulle Airport', 'France', NULL),
	('YVR', 'Vancouver International Airport', 'Canada', 'BC');

INSERT INTO airline (air_id, name, country_of_origin) VALUES
	('AE', 'Abbott Express', 'United States'),
	('TL', 'Richmond Hound Air', 'United Kingdom'),
	('UA', 'United Airlines', 'United States'),
	('AF', 'Air France', 'France');

INSERT INTO customer (email, home_airport, first_name, last_name, middle_initial) VALUES
	('janine.teagues@abbott.edu', 'PHL', 'Janine', 'Teagues', 'L'),
	('gregory.eddie@abbott.edu', 'PHL', 'Gregory', 'Eddie', NULL),
	('barbara.howard@abbott.edu', 'PHL', 'Barbara', 'Howard', 'A'),
	('ted.lasso@richmondfc.co.uk', 'ORD', 'Ted', 'Lasso', 'M'),
	('roy.kent@richmondfc.co.uk', 'LHR', 'Roy', 'Kent', NULL);

INSERT INTO address (address_id, email, street, city, state, country, zip_code) VALUES
	(1, 'janine.teagues@abbott.edu', '5240 N 5th St', 'Philadelphia', 'PA', 'United States', '19120'),
	(2, 'gregory.eddie@abbott.edu', '1420 Locust St', 'Philadelphia', 'PA', 'United States', '19102'),
	(3, 'barbara.howard@abbott.edu', '2100 S Broad St', 'Philadelphia', 'PA', 'United States', '19145'),
	(4, 'ted.lasso@richmondfc.co.uk', '1060 W Addison St', 'Chicago', 'IL', 'United States', '60613'),
	(5, 'roy.kent@richmondfc.co.uk', '12 Richmond Green', 'London', NULL, 'United Kingdom', 'TW9 1LX');

INSERT INTO credit_card (card_number, email, address_id, sec_code, first_name, last_name, exp_date) VALUES
	('4532758912345678', 'janine.teagues@abbott.edu', 1, '742', 'Janine', 'Teagues', '2028-09-30'),
	('4111222233334444', 'gregory.eddie@abbott.edu', 2, '319', 'Gregory', 'Eddie', '2027-12-31'),
	('4929881234567890', 'barbara.howard@abbott.edu', 3, '118', 'Barbara', 'Howard', '2029-03-31'),
	('5424180123456789', 'ted.lasso@richmondfc.co.uk', 4, '555', 'Ted', 'Lasso', '2029-05-31'),
	('4000123456789010', 'roy.kent@richmondfc.co.uk', 5, '999', 'Roy', 'Kent', '2028-01-31');

INSERT INTO booking (booking_id, email) VALUES
	(1, 'janine.teagues@abbott.edu'),
	(2, 'gregory.eddie@abbott.edu'),
	(3, 'ted.lasso@richmondfc.co.uk');

INSERT INTO flight (air_id, flight_number, flight_date, departure_airport, arrival_airport, departure_time, arrival_time, first_class_seats, economy_seats) VALUES
	('AE', 101, '2026-11-20', 'PHL', 'ORD', '2026-11-20 08:30:00', '2026-11-20 10:15:00', 12, 120),
	('AE', 102, '2026-11-25', 'ORD', 'PHL', '2026-11-25 14:00:00', '2026-11-25 17:15:00', 12, 120),
	('TL', 201, '2026-11-18', 'LHR', 'ORD', '2026-11-18 11:00:00', '2026-11-18 14:30:00', 20, 200),
	('UA', 305, '2026-12-05', 'PHL', 'SEA', '2026-12-05 07:00:00', '2026-12-05 10:45:00', 16, 150),
	('AF', 441, '2026-12-10', 'ORD', 'CDG', '2026-12-10 17:30:00', '2026-12-11 08:45:00', 24, 250);
	
INSERT INTO price (air_id, flight_number, flight_date, class, amount) VALUES
	('AE', 101, '2026-11-20', 'Economy', 180.00),
	('AE', 101, '2026-11-20', 'First', 450.00),
	('AE', 102, '2026-11-25', 'Economy', 195.00),
	('AE', 102, '2026-11-25', 'First', 480.00),
	('TL', 201, '2026-11-18', 'Economy', 650.00),
	('TL', 201, '2026-11-18', 'First', 2200.00),
	('UA', 305, '2026-12-05', 'Economy', 240.00),
	('UA', 305, '2026-12-05', 'First', 620.00),
	('AF', 441, '2026-12-10', 'Economy', 890.00),
	('AF', 441, '2026-12-10', 'First', 2800.00);

INSERT INTO ticket (air_id, flight_number, flight_date, seat_number, booking_id, card_number, class) VALUES
-- Janine booked two First Class seats to Chicago (one for herself, one for Gregory) on her card:
	('AE', 101, '2026-11-20', '02A', 1, '4532758912345678', 'First'),
	('AE', 101, '2026-11-20', '02B', 1, '4532758912345678', 'First'),
-- Janine's return flight alone in Economy:
	('AE', 102, '2026-11-25', '14C', 1, '4532758912345678', 'Economy'),
-- Gregory's separate solo trip to Seattle:
	('UA', 305, '2026-12-05', '10D', 2, '4111222233334444', 'Economy'),
-- Ted Lasso flying First Class transatlantic into O'Hare:
	('TL', 201, '2026-11-18', '01A', 3, '5424180123456789', 'First');