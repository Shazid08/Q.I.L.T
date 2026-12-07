"""Composition taxable person: Bill of Supply.

- ``company_profiles.is_composition_dealer``: the on/off setting, off for every
  company, so nobody sees a change until they turn it on.
- ``invoices.is_bill_of_supply``: whether the bill was issued as a Bill of Supply,
  false on every existing bill.

Additive and safe on existing data: two columns with a constant default, so no
existing row is changed. Every statement is idempotent. No new table, so no
row-level-security change is needed.
"""

from sqlalchemy import text


def up(conn) -> None:
    conn.execute(text(
        "ALTER TABLE company_profiles "
        "ADD COLUMN IF NOT EXISTS is_composition_dealer BOOLEAN NOT NULL DEFAULT FALSE"
    ))
    conn.execute(text(
        "ALTER TABLE invoices "
        "ADD COLUMN IF NOT EXISTS is_bill_of_supply BOOLEAN NOT NULL DEFAULT FALSE"
    ))


def down(conn) -> None:
    conn.execute(text("ALTER TABLE invoices DROP COLUMN IF EXISTS is_bill_of_supply"))
    conn.execute(text("ALTER TABLE company_profiles DROP COLUMN IF EXISTS is_composition_dealer"))