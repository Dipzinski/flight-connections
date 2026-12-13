import uuid

import pytest

from flights.db import connect
from flights.load import create_staging


@pytest.fixture
def conn():
    """A connection whose tables live in a temporary schema, so tests never touch real data."""
    connection = connect()
    schema = f"test_{uuid.uuid4().hex[:12]}"
    with connection, connection.cursor() as cur:
        cur.execute(f"CREATE SCHEMA {schema}")
        cur.execute(f"SET search_path TO {schema}")
    create_staging(connection)
    yield connection
    connection.rollback()
    with connection, connection.cursor() as cur:
        cur.execute(f"DROP SCHEMA {schema} CASCADE")
    connection.close()
