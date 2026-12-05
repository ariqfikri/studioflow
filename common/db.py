import os
from contextlib import contextmanager


def get_settings():
    return {
        "host": os.environ.get("PGHOST", "localhost"),
        "port": os.environ.get("PGPORT", "5432"),
        "dbname": os.environ.get("PGDATABASE", "studioflow"),
        "user": os.environ.get("PGUSER", "studioflow"),
        "password": os.environ.get("PGPASSWORD", "studioflow"),  
    }


def connect():
    import psycopg2  
    return psycopg2.connect(**get_settings())


@contextmanager
def transaction():
    conn = connect()
    try:
        with conn:
            with conn.cursor() as cur:
                yield cur
    finally:
        conn.close()