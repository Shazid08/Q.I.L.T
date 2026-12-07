"""End-to-end tests for Composition Dealer Bill of Supply invoicing."""

from datetime import date
from decimal import Decimal

from quotation_helpers import GST_KA, GST_MH, create_ledger, create_product, ok, seed_company

from src.models.company import CompanyProfile
from src.models.invoice import Invoice
from src.models.product import Product
from src.services.pdf_templates import _build_invoice_html
from src.services.pdf_templates.invoice_design import InvoiceDesign
from src.services.pdf_templates.thermal_template import _build_thermal_html, thermal_invoice_doc


def _enable_composition(client, enabled: bool = True) -> dict:
    return ok(
        client.put(
            "/api/company/",
            json={
                "name": "Acme Traders",
                "address": "1 Market Road",
                "gst": GST_MH,
                "currency_code": "INR",
                "is_composition_dealer": enabled,
            },
        )
    )


def test_composition_dealer_sales_create_update_and_purchase_isolation(client, db_session):
    seed_company(client)
    updated_company = _enable_composition(client, True)
    assert updated_company["is_composition_dealer"] is True

    buyer = create_ledger(client, name="Buyer", gst=GST_KA)
    product = create_product(client, name="Widget", price=200, gst_rate=18)

    # Give the product a non-slab GST rate to verify validation does not block Bills of Supply.
    db_session.get(Product, product["id"]).gst_rate = Decimal("17.99")
    db_session.commit()

    sale = ok(
        client.post(
            "/api/invoices/",
            json={
                "ledger_id": buyer["id"],
                "voucher_type": "sales",
                "invoice_date": date.today().isoformat(),
                "tax_inclusive": False,
                "items": [{"product_id": product["id"], "quantity": 2, "unit_price": 150}],
            },
        ),
        200,
    )
    assert sale["is_bill_of_supply"] is True
    assert float(sale["taxable_amount"]) == 300.0
    assert float(sale["total_tax_amount"]) == 0.0
    assert float(sale["total_amount"]) == 300.0
    assert float(sale["items"][0]["gst_rate"]) == 0.0

    # Toggling composition mode off must NOT retroactively turn a saved Bill of Supply into a taxed bill.
    _enable_composition(client, False)
    edited_sale = ok(
        client.put(
            f"/api/invoices/{sale['id']}",
            json={
                "ledger_id": buyer["id"],
                "voucher_type": "sales",
                "invoice_date": date.today().isoformat(),
                "tax_inclusive": False,
                "items": [{"product_id": product["id"], "quantity": 3, "unit_price": 150}],
            },
        ),
        200,
    )
    assert edited_sale["is_bill_of_supply"] is True
    assert float(edited_sale["total_tax_amount"]) == 0.0
    assert float(edited_sale["total_amount"]) == 450.0

    # Purchase bills remain taxed even when composition dealer is enabled.
    _enable_composition(client, True)
    slab_product = create_product(client, sku="RAW-1", name="Raw Material", price=100, gst_rate=18)
    purchase = ok(
        client.post(
            "/api/invoices/",
            json={
                "ledger_id": buyer["id"],
                "voucher_type": "purchase",
                "supplier_invoice_number": "SUP-1",
                "invoice_date": date.today().isoformat(),
                "tax_inclusive": False,
                "items": [{"product_id": slab_product["id"], "quantity": 2, "unit_price": 100}],
            },
        ),
        200,
    )
    assert purchase["is_bill_of_supply"] is False
    assert float(purchase["total_tax_amount"]) == 36.0
    assert float(purchase["total_amount"]) == 236.0


def test_bill_of_supply_pdf_and_thermal_templates_omit_gst_columns_and_breakups(client, db_session):
    seed_company(client)
    _enable_composition(client, True)
    buyer = create_ledger(client, name="Composition Customer", gst=GST_MH)
    product = create_product(client, name="Notebook", price=120, gst_rate=12)

    sale = ok(
        client.post(
            "/api/invoices/",
            json={
                "ledger_id": buyer["id"],
                "voucher_type": "sales",
                "invoice_date": date.today().isoformat(),
                "discount_type": "net",
                "discount_value": 20,
                "discount_mode": "before_tax",
                "items": [{"product_id": product["id"], "quantity": 2, "unit_price": 100}],
            },
        ),
        200,
    )

    invoice = db_session.get(Invoice, sale["id"])
    products = db_session.query(Product).all()

    standard_html = _build_invoice_html(invoice, products, [])
    assert "Bill of Supply" in standard_html
    assert "Tax Invoice" not in standard_html
    assert "CGST" not in standard_html
    assert "Total tax:" not in standard_html
    assert "Tax payable on reverse charge" not in standard_html

    modern_html = _build_invoice_html(invoice, products, [], design=InvoiceDesign("modern", "blue", "left"))
    assert "Bill of Supply" in modern_html
    assert "Tax Invoice" not in modern_html
    assert "HSN/SAC-wise tax summary" not in modern_html
    assert "Reverse charge" not in modern_html

    classic_html = _build_invoice_html(invoice, products, [], design=InvoiceDesign("classic", "blue", "left"))
    assert "BILL OF SUPPLY" in classic_html
    assert "TAX INVOICE" not in classic_html
    assert "Tax Amount (in words)" not in classic_html
    assert "Reverse Charge" not in classic_html

    thermal_html = _build_thermal_html(thermal_invoice_doc(invoice, products), 80)
    assert "Bill of Supply" in thermal_html
    assert "GST summary" not in thermal_html
    assert "CGST" not in thermal_html
