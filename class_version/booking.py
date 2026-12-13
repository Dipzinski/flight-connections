# ---------- search and book flights ----------
# Every flight on a day that still has a free seat, with the price of each class.
# LEFT JOIN on ticket so a flight with no tickets sold still shows up.
# The price comes back NULL (None in python) if that class is sold out.
FLIGHTS_SQL = """
SELECT f.air_id, f.flight_number, f.flight_date, f.departure_airport, f.arrival_airport,
       f.departure_time, f.arrival_time,
       CASE WHEN SUM(CASE WHEN t.class = 'Economy' THEN 1 ELSE 0 END) < f.economy_seats THEN pe.amount END,
       CASE WHEN SUM(CASE WHEN t.class = 'First' THEN 1 ELSE 0 END) < f.first_class_seats THEN pf.amount END
FROM flight f
JOIN price pe ON pe.air_id = f.air_id AND pe.flight_number = f.flight_number
     AND pe.flight_date = f.flight_date AND pe.class = 'Economy'
JOIN price pf ON pf.air_id = f.air_id AND pf.flight_number = f.flight_number
     AND pf.flight_date = f.flight_date AND pf.class = 'First'
LEFT JOIN ticket t ON t.air_id = f.air_id AND t.flight_number = f.flight_number
     AND t.flight_date = f.flight_date
WHERE f.flight_date = %s
GROUP BY f.air_id, f.flight_number, f.flight_date, pe.amount, pf.amount
HAVING SUM(CASE WHEN t.class = 'Economy' THEN 1 ELSE 0 END) < f.economy_seats
    OR SUM(CASE WHEN t.class = 'First' THEN 1 ELSE 0 END) < f.first_class_seats
"""
# columns in each flight row:
# 0 airline, 1 flight number, 2 date, 3 from, 4 to, 5 departs, 6 arrives, 7 economy price, 8 first price


def find_trips(start, end, day, max_flights):
    # every way to get from start to end using flights on that day
    flights = query(FLIGHTS_SQL, (day,))
    trips = []
    todo = [[f] for f in flights if f[3] == start]
    while todo:
        trip = todo.pop()
        last = trip[-1]
        if last[4] == end:
            trips.append(trip)
        elif max_flights == 0 or len(trip) < max_flights:
            been = [f[3] for f in trip]
            for f in flights:
                # leaves from where we landed, after we land, and doesnt go back to an airport we were at
                if f[3] == last[4] and f[5] > last[6] and f[4] not in been:
                    todo.append(trip + [f])
    return trips


def total_price(trip, col):
    # col 7 = economy, 8 = first. no price if any flight in the trip is sold out in that class
    total = 0
    for f in trip:
        if f[col] is None:
            return None
        total += f[col]
    return total


def pick_trip(start, end, day, max_flights, max_hours, max_price, sort_by):
    results = []
    for trip in find_trips(start, end, day, max_flights):
        econ = total_price(trip, 7)
        first = total_price(trip, 8)
        length = trip[-1][6] - trip[0][5]
        cheapest = econ if econ is not None else first  # first class always costs more
        if cheapest is None or (max_price and cheapest > max_price):
            continue
        if max_hours and length.total_seconds() > max_hours * 3600:
            continue
        results.append((trip, econ, first, length, cheapest))
    # sort by trip length or by cheapest price
    results.sort(key=lambda r: r[3] if sort_by == "2" else r[4])

    print(f"\n{start} to {end} on {day}:")
    if not results:
        print("No flights found.")
        return None
    for i, (trip, econ, first, length, cheapest) in enumerate(results, 1):
        route = " -> ".join([trip[0][3]] + [f[4] for f in trip])
        print(f"{i}. {route}  leaves {trip[0][5]}  arrives {trip[-1][6]}  length {length}  "
              f"economy {econ or 'full'}  first {first or 'full'}")
    while True:
        n = int(ask("Trip # to see its flights (0 to cancel)"))
        if n == 0:
            return None
        if not 1 <= n <= len(results):
            raise ValueError("no trip with that number")
        for f in results[n - 1][0]:
            print(f"   {f[0]} {f[1]}: {f[3]} {f[5]} -> {f[4]} {f[6]} ({f[6] - f[5]})  "
                  f"economy {f[7] or 'full'}  first {f[8] or 'full'}")
        if ask("Book this trip? (y/n)").lower() == "y":
            return results[n - 1]


def search(email):
    start = ask("From (airport code)").upper()
    end = ask("To (airport code)").upper()
    day = ask("Departure date (YYYY-MM-DD)")
    back_day = optional("Return date (YYYY-MM-DD) for a round trip")
    # 0 means no limit. the limits count for each direction on its own
    max_flights = int(optional("Max number of flights") or 0)
    max_hours = float(optional("Max trip length in hours") or 0)
    max_price = float(optional("Max price") or 0)
    sort_by = ask("Sort by 1) price or 2) trip length")

    trip = pick_trip(start, end, day, max_flights, max_hours, max_price, sort_by)
    if trip is None:
        return
    trips = [trip]
    if back_day:
        trip = pick_trip(end, start, back_day, max_flights, max_hours, max_price, sort_by)
        if trip is None:
            return
        trips.append(trip)
    book(email, trips)


def book(email, trips):
    # trips has one entry for each direction: (flights, economy total, first total, length, cheapest)
    seat_class = ask("Economy or First").capitalize()
    if seat_class not in ("Economy", "First"):
        raise ValueError("class has to be Economy or First")
    col = 1 if seat_class == "Economy" else 2
    flights = []
    total = 0
    for t in trips:
        if t[col] is None:
            print(f"{seat_class} is sold out on this trip.")
            return
        flights += t[0]
        total += t[col]

    card = pick_card(email, "Card # to pay with")
    if card is None:
        return
    if ask(f"Book {len(flights)} flight(s) in {seat_class} for ${total}? (y/n)").lower() != "y":
        print("Booking cancelled.")
        return

    # the sample data puts booking ids in by hand, so fix the counter first (same as addresses)
    resync("booking", "booking_id")
    # one transaction: the booking and all its tickets get saved together or not at all
    with conn, conn.cursor() as cur:
        cur.execute("INSERT INTO booking (email) VALUES (%s) RETURNING booking_id", (email,))
        booking_id = cur.fetchone()[0]
        for f in flights:
            # give them the first free seat, E1, E2... for economy or F1, F2... for first
            cur.execute("SELECT seat_number FROM ticket WHERE air_id = %s AND flight_number = %s "
                        "AND flight_date = %s", f[:3])
            taken = [row[0] for row in cur.fetchall()]
            n = 1
            while seat_class[0] + str(n) in taken:
                n += 1
            cur.execute("INSERT INTO ticket (air_id, flight_number, flight_date, seat_number, booking_id, "
                        "card_number, class) VALUES (%s, %s, %s, %s, %s, %s, %s)",
                        f[:3] + (seat_class[0] + str(n), booking_id, card, seat_class))
    print(f"Booked! Your booking number is {booking_id}.")


# ---------- my bookings ----------
def list_bookings(email):
    # one row per ticket, the join to price gets what each flight cost in the class they booked
    rows = query("""
        SELECT b.booking_id, t.air_id, t.flight_number, f.departure_airport, f.arrival_airport,
               f.departure_time, t.class, t.seat_number, p.amount
        FROM booking b
        JOIN ticket t ON t.booking_id = b.booking_id
        JOIN flight f ON f.air_id = t.air_id AND f.flight_number = t.flight_number AND f.flight_date = t.flight_date
        JOIN price p ON p.air_id = t.air_id AND p.flight_number = t.flight_number
             AND p.flight_date = t.flight_date AND p.class = t.class
        WHERE b.email = %s
        ORDER BY b.booking_id, f.departure_time""", (email,))
    last = None
    for bid, air, num, dep, arr, leaves, seat_class, seat, amount in rows:
        if bid != last:
            print(f"Booking {bid}:")
            last = bid
        print(f"   {air} {num}: {dep} -> {arr}  leaves {leaves}  {seat_class} seat {seat}  ${amount}")
    if not rows:
        print("No bookings yet.")
    return rows


def cancel_booking(email):
    if not list_bookings(email):
        return
    bid = int(ask("Booking # to cancel"))
    if ask("Are you sure? (y/n)").lower() != "y":
        return
    # ticket has ON DELETE CASCADE, so deleting the booking deletes its tickets and frees the seats
    n = execute("DELETE FROM booking WHERE booking_id = %s AND email = %s", (bid, email))
    print("Booking cancelled." if n else "No such booking.")


