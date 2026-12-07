"""Add optional business nickname to company_profiles."""

from sqlalchemy import text


def up(conn) -> None:
    conn.execute(
        text("ALTER TABLE company_profiles ADD COLUMN IF NOT EXISTS nickname VARCHAR(120)")
    )


def down(conn) -> None:
    conn.execute(text("ALTER TABLE company_profiles DROP COLUMN IF EXISTS nickname"))
