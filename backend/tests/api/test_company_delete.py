"""Tests for deleting a business profile with admin password confirmation."""

from datetime import date

from fastapi import Depends
from quotation_helpers import GST_KA, GST_MH, create_ledger, create_product, ok, seed_company
from sqlalchemy.orm import Session

from app_main import app
from src.api.deps import get_current_user
from src.core.security import get_password_hash
from src.db.session import get_db
from src.models.company import CompanyProfile
from src.models.global_settings import GlobalSettings
from src.models.invoice import Invoice
from src.models.user import User, UserRole


def _company_payload(name: str, gst: str = GST_MH) -> dict:
    return {
        "name": name,
        "address": "1 Market Road",
        "gst": gst,
        "phone_number": "9876543210",
        "currency_code": "INR",
    }


def _allow_multiple_companies(db_session: Session) -> None:
    row = db_session.query(GlobalSettings).filter(GlobalSettings.id == 1).first()
    if row:
        row.max_companies = 10
    else:
        db_session.add(GlobalSettings(id=1, max_companies=10))
    db_session.commit()


def _set_admin_password(db_session: Session, password: str) -> User:
    user = db_session.query(User).filter(User.email == "test@example.com").first()
    if user is None:
        user = User(
            email="test@example.com",
            full_name="Test Admin",
            hashed_password=get_password_hash(password),
            role=UserRole.admin,
        )
        db_session.add(user)
    else:
        user.role = UserRole.admin
        user.hashed_password = get_password_hash(password)
    db_session.commit()
    db_session.refresh(user)
    return user


def _with_persistent_user(password: str):
    def _override(db: Session = Depends(get_db)) -> User:
        user = db.query(User).filter(User.email == "test@example.com").first()
        if user is None:
            return _set_admin_password(db, password)
        return user

    old_override = app.dependency_overrides.get(get_current_user)
    app.dependency_overrides[get_current_user] = _override
    return old_override


def _restore_user(old_override) -> None:
    if old_override is None:
        app.dependency_overrides.pop(get_current_user, None)
    else:
        app.dependency_overrides[get_current_user] = old_override


def test_delete_company_requires_admin_password_and_name_confirmation(client, db_session):
    seed_company(client)
    user = _set_admin_password(db_session, "Secret#1234")
    old_override = _with_persistent_user("Secret#1234")
    try:
        company = db_session.query(CompanyProfile).first()
        assert company is not None

        bad_pw = client.post(
            "/api/company/delete",
            json={"password": "WrongPassword", "confirm_name": company.name},
        )
        assert bad_pw.status_code == 400
        assert "Incorrect admin password" in bad_pw.json()["detail"]

        bad_name = client.post(
            "/api/company/delete",
            json={"password": "Secret#1234", "confirm_name": "Wrong Name"},
        )
        assert bad_name.status_code == 400
        assert "does not match" in bad_name.json()["detail"]

        # Passwordless (e.g. OAuth-only) accounts must set a password first
        user.hashed_password = None
        db_session.commit()
        no_pw = client.post(
            "/api/company/delete",
            json={"password": "anything", "confirm_name": company.name},
        )
        assert no_pw.status_code == 400
        assert "Set an account password" in no_pw.json()["detail"]
    finally:
        _restore_user(old_override)


def test_delete_company_rejects_non_admin_and_cleans_all_company_records(client, db_session):
    _allow_multiple_companies(db_session)
    first = seed_company(client)
    user = _set_admin_password(db_session, "Secret#1234")
    old_override = _with_persistent_user("Secret#1234")
    try:
        buyer = create_ledger(client, name="Buyer One", gst=GST_KA)
        product = create_product(client, name="Widget", price=100, gst_rate=18)
        ok(
            client.post(
                "/api/invoices/",
                json={
                    "ledger_id": buyer["id"],
                    "voucher_type": "sales",
                    "invoice_date": date.today().isoformat(),
                    "items": [{"product_id": product["id"], "quantity": 1, "unit_price": 100}],
                },
            )
        )
        ok(client.post("/api/company/terms", json={"content": "No returns"}))

        # Non-admin must receive 403
        user.role = UserRole.manager
        db_session.commit()
        forbidden = client.post(
            "/api/company/delete",
            json={"password": "Secret#1234", "confirm_name": "Acme Traders"},
        )
        assert forbidden.status_code == 403

        user.role = UserRole.admin
        db_session.commit()

        # Create a second company to verify switching on delete of the first
        second = ok(client.post("/api/company/companies", json=_company_payload("Beta Traders", GST_KA)))
        assert second["id"] != first["id"]

        # Delete first company while selected via X-Company-Id
        first_id = first["id"]
        deleted = ok(
            client.post(
                "/api/company/delete",
                headers={"X-Company-Id": str(first_id)},
                json={"password": "Secret#1234", "confirm_name": "Acme Traders"},
            )
        )
        assert deleted["deleted_company_id"] == first_id
        assert deleted["next_active_company_id"] == second["id"]
        assert db_session.get(CompanyProfile, first_id) is None
        assert db_session.query(Invoice).filter(Invoice.company_id == first_id).count() == 0

        # Delete the last remaining company -> active_company_id becomes None
        deleted_last = ok(
            client.post(
                "/api/company/delete",
                headers={"X-Company-Id": str(second["id"])},
                json={"password": "Secret#1234", "confirm_name": "Beta Traders"},
            )
        )
        assert deleted_last == {"deleted_company_id": second["id"], "next_active_company_id": None}
        assert db_session.query(CompanyProfile).count() == 0
        assert ok(client.get("/api/company/companies")) == []
        assert ok(client.get("/api/company/"))["name"] == ""
    finally:
        _restore_user(old_override)
