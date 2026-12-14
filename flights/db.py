"""Database connection. Settings come from .env (see .env.example)."""
from pathlib import Path

import psycopg2
from dotenv import load_dotenv

ROOT = Path(__file__).resolve().parent.parent


def connect():
    load_dotenv(ROOT / ".env")
    # psycopg2 reads PGHOST, PGUSER, PGPASSWORD... itself.
    # Postgres assumes a spinning disk by default and avoids indexes it should use on an SSD.
    return psycopg2.connect("", options="-c random_page_cost=1.1")
