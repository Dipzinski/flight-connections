"""Database connection. Settings come from .env (see .env.example)."""
from pathlib import Path

import psycopg2
from dotenv import load_dotenv

ROOT = Path(__file__).resolve().parent.parent


def connect():
    load_dotenv(ROOT / ".env")
    return psycopg2.connect("")  # psycopg2 reads PGHOST, PGUSER, PGPASSWORD... itself
