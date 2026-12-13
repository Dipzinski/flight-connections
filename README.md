# Flight Connections

Work in progress. I'm building an app to search and book trips on real US flights and see how likely you are to miss a connection.

It started as a group project for CS 425 (databases) at Illinois Tech. `class_version` has the parts I did: the schema, flight search, and booking. It won't run by itself because it uses helper functions from the group repo: https://github.com/Christopher-Arzate/AirportSQL

## Load one month of flights

You need PostgreSQL and Python 3.12. The data is the US government's [on-time performance file](https://www.transtats.bts.gov/), about 30 MB a month.

```bash
python3.12 -m venv .venv && .venv/bin/pip install -r requirements.txt
cp .env.example .env        # then add your database password
createdb -h localhost -U postgres flight_connections
.venv/bin/python -m flights.load 2026 9
.venv/bin/python -m pytest
```

So far this loads September 2026 into a staging table: 570,266 rows in the file, 570,266 rows staged ([data profile](docs/results/2026-09_profile.txt)).

## How AI was used

Claude Code wrote the data loader, its tests, and the data profile. The code in `class_version` is mine from class.
