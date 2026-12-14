# Flight Connections

**When should a plane wait for late connecting passengers?**

If a flight leaves O'Hare on time, some people miss it by minutes. If it waits, everyone on board may land late. I'm using real US flight records to find a rule for when waiting is worth it, and I'll test that rule on months it hasn't seen.

Work in progress: one month of flights is loaded and checked, and the analysis is next.

It grew out of a group project for CS 425 (databases) at Illinois Tech, an airline booking app. `class_version` has the parts I did: the schema, flight search, and booking. It won't run by itself because it uses helper functions from the group repo: https://github.com/Christopher-Arzate/AirportSQL

## Load one month of flights

You need PostgreSQL and Python 3.12. The data is the US government's [on-time performance file](https://www.transtats.bts.gov/), about 30 MB a month.

```bash
python3.12 -m venv .venv && .venv/bin/pip install -r requirements.txt
cp .env.example .env        # then add your database password
createdb -h localhost -U postgres flight_connections
.venv/bin/python -m flights.load 2026 9
.venv/bin/python -m pytest
```

September 2026 has 570,266 rows: 570,256 loaded and 10 rejected. The rejected flights have a scheduled flight time that doesn't match their own arrival time, like Pittsburgh to LaGuardia in 43 minutes. See the [load report](docs/results/2026-09_load.txt) and [data profile](docs/results/2026-09_profile.txt).

## Tables

```mermaid
erDiagram
    airline ||--o{ flight_history : flies
    airport ||--o{ flight_history : "departs from"
    airport ||--o{ flight_history : "arrives at"
    staging_flight ||--o| rejected_flight : "fails a check"

    flight_history {
        char air_id PK, FK
        int flight_number PK
        date flight_date PK
        char departure_airport PK, FK
        char arrival_airport FK
        timestamptz scheduled_departure
        timestamptz scheduled_arrival
        int departure_delay
        int arrival_delay
        boolean cancelled
        boolean diverted
        varchar tail_number
    }
    airline {
        char air_id PK
        text name
    }
    airport {
        char iata_code PK
        text name
        text city
        char state
        text time_zone
    }
    staging_flight {
        date source_month PK
        int source_line PK
        text other_columns "as they came in the file"
    }
    rejected_flight {
        date source_month PK, FK
        int source_line PK, FK
        text reason
    }
```

- The file arrives as text in `staging_flight`. Rows that pass every check move to `flight_history`, and the rest are listed in `rejected_flight` with a reason.
- The departure airport is part of the key because one flight number can fly several legs in a day. Without it, 186,473 September rows share a key with another row.
- BTS gives local times. They're stored as exact moments, so flights in different time zones can be compared.

## How AI was used

I'm building this with Claude Code, which drafted the loader, tables and tests. The code in `class_version` is mine from class.
