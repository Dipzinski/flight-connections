-- Deletes the tables if they already exist so we start fresh.
DROP TABLE IF EXISTS ticket;
DROP TABLE IF EXISTS price;
DROP TABLE IF EXISTS credit_card;
DROP TABLE IF EXISTS flight;
DROP TABLE IF EXISTS booking;
DROP TABLE IF EXISTS address;
DROP TABLE IF EXISTS customer;
DROP TABLE IF EXISTS airline;
DROP TABLE IF EXISTS airport;



CREATE TABLE airport (
    iata_code CHAR(3) PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    country VARCHAR(50) NOT NULL,
    state VARCHAR(50),
	CONSTRAINT iata_length CHECK (length(iata_code) = 3),
	CONSTRAINT airport_state CHECK ( (country IN ('United States','USA','US','Canada') AND state IS NOT NULL)
	OR (country NOT IN ('United States','USA','US','Canada') AND state IS NULL ) )
);


-- AIRLINE Table
CREATE TABLE airline (
    air_id CHAR(2) PRIMARY KEY
	CHECK (length(air_id) = 2),
    name VARCHAR(100) NOT NULL,
    country_of_origin VARCHAR(50)
);



CREATE TABLE customer (
    email VARCHAR(100) PRIMARY KEY,
    home_airport CHAR(3) NOT NULL,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    middle_initial CHAR(1),
    FOREIGN KEY (home_airport) REFERENCES airport(iata_code)
);



CREATE TABLE address (
    address_id SERIAL PRIMARY KEY,
    email VARCHAR(100) NOT NULL,
    country VARCHAR(50) NOT NULL,
    state VARCHAR(50),
    city VARCHAR(50) NOT NULL,
    street VARCHAR(100) NOT NULL,
    zip_code VARCHAR(10),
    FOREIGN KEY (email) REFERENCES customer(email),
	CONSTRAINT address_state CHECK ( (country IN ('United States','USA','US','Canada') AND state IS NOT NULL)
	OR (country NOT IN ('United States','USA','US','Canada') AND state IS NULL ) )
);


CREATE TABLE booking (
    booking_id SERIAL PRIMARY KEY,
    email VARCHAR(100) NOT NULL,
    FOREIGN KEY (email) REFERENCES customer(email)
);



-- PK: (air_id, flight_number, flight_date)
-- FK: air_id -> airline(air_id)
-- FK: departure_airport -> airport(iata_code)
-- FK: arrival_airport -> airport(iata_code)
-- Checks: a flight can't leave and arrive at the same airport, and the
-- number of seats can't be negative.
CREATE TABLE flight (
    air_id CHAR(2) NOT NULL,
    flight_number INT NOT NULL,
    flight_date DATE NOT NULL,
    departure_airport CHAR(3) NOT NULL,
    arrival_airport CHAR(3) NOT NULL,
    departure_time TIMESTAMP NOT NULL,
    arrival_time TIMESTAMP NOT NULL,
    first_class_seats INT,
    economy_seats INT,
    PRIMARY KEY (air_id, flight_number, flight_date),
    FOREIGN KEY (air_id) REFERENCES airline(air_id),
    FOREIGN KEY (departure_airport) REFERENCES airport(iata_code),
    FOREIGN KEY (arrival_airport) REFERENCES airport(iata_code),
    CHECK (departure_airport <> arrival_airport),
	CONSTRAINT air_id_length CHECK (length(air_id) = 2),
    CHECK (first_class_seats >= 0 AND economy_seats >= 0 )
	
);



-- PK: card_number (VARCHAR not INT so it's not treated like a math number)
-- FK: email -> customer(email)          (who owns the card)
-- FK: address_id -> address(address_id) (the billing address for the card)
CREATE TABLE credit_card (
    card_number VARCHAR(16) PRIMARY KEY,
    email VARCHAR(100) NOT NULL,
    address_id INT NOT NULL,
    sec_code VARCHAR(4) NOT NULL,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    exp_date DATE NOT NULL,
    FOREIGN KEY (email) REFERENCES customer(email),
    FOREIGN KEY (address_id) REFERENCES address(address_id)
);


-- 2 rows in table for every flight first class price and economy
-- PK: (air_id, flight_number, flight_date, class)
-- FK: (air_id, flight_number, flight_date) -> flight
-- first class price > economy class price
CREATE TABLE price (
    air_id CHAR(2) NOT NULL,
    flight_number INT NOT NULL,
    flight_date DATE NOT NULL,
    class VARCHAR(10) NOT NULL,
    amount DECIMAL(10,2) NOT NULL,
    PRIMARY KEY (air_id, flight_number, flight_date, class),
    FOREIGN KEY (air_id, flight_number, flight_date) REFERENCES flight(air_id, flight_number, flight_date),
    CONSTRAINT price_class CHECK (class IN ('First', 'Economy')),
    CONSTRAINT price_positive CHECK (amount > 0)
);

-- PK: (air_id, flight_number, flight_date, seat_number)
-- FK: (booking_id) -> booking
-- FK: (card_number) -> credit_card
-- FK: (air_id, flight_number, flight_date, class) -> price
-- referencing price garantee that a ticket will be issuing
-- for a flight that has assigned class prices to it. 
CREATE TABLE ticket (
    air_id CHAR(2) NOT NULL,
    flight_number INT NOT NULL,
    flight_date DATE NOT NULL,
    seat_number VARCHAR(4) NOT NULL,
    booking_id INT NOT NULL,
    card_number VARCHAR(16) NOT NULL,
    class VARCHAR(10) NOT NULL,
    PRIMARY KEY (air_id, flight_number, flight_date, seat_number),
    FOREIGN KEY (air_id, flight_number, flight_date, class) REFERENCES price (air_id, flight_number, flight_date, class),
    FOREIGN KEY (booking_id) REFERENCES booking(booking_id) ON DELETE CASCADE,
    FOREIGN KEY (card_number) REFERENCES credit_card(card_number),
    CHECK (class IN ('First', 'Economy'))
);


-- INDEXES
-- flight search using  departure airport arrival airport and date
CREATE INDEX flight_search_idx ON flight(departure_airport, arrival_airport, flight_date);

-- show a customer all their bookings
CREATE INDEX booking_email_idx ON booking(email);

-- show all the tickets/flights in one booking
CREATE INDEX ticket_booking_idx ON ticket(booking_id);

-- show a customer their saved cards and addresses
CREATE INDEX card_email_idx ON credit_card(email);
CREATE INDEX address_email_idx ON address(email);
