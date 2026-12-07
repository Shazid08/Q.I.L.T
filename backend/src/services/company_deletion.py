"""Transactional cascade deletion for a company profile and all of its scoped records."""

from sqlalchemy import or_
from sqlalchemy.orm import Session

from src.models.api_key import ApiKey
from src.models.bom import BillOfMaterial
from src.models.buyer import Buyer
from src.models.company import CompanyProfile
from src.models.company_account import CompanyAccount
from src.models.company_membership import CompanyMembership
from src.models.company_term import CompanyTerm
from src.models.credit_note import CreditNote, CreditNoteInvoiceRef, CreditNoteItem
from src.models.delivery_challan import DeliveryChallan, DeliveryChallanItem
from src.models.email_log import EmailLog
from src.models.eway_bill import EwayBillTransporter
from src.models.financial_year import FinancialYear
from src.models.inventory import Inventory
from src.models.invoice import Invoice, InvoiceItem
from src.models.invoice_series import InvoiceSeries
from src.models.ledger_address import LedgerAddress
from src.models.oauth import OAuthAuthorizationCode, OAuthToken
from src.models.payment import Payment, PaymentInvoiceAllocation
from src.models.product import Product
from src.models.product_bulk_update import ProductBulkUpdate
from src.models.product_serial import ProductSerial
from src.models.production_transaction import ProductionTransaction
from src.models.quotation import Quotation, QuotationItem
from src.models.sales_person import SalesPerson
from src.models.share_link import ShareLink
from src.models.user import User


def _ids(db: Session, column, filter_expr) -> list[int]:
    return [row[0] for row in db.query(column).filter(filter_expr).all()]


def delete_company_profile_data(db: Session, company_id: int) -> None:
    """Permanently delete a company profile and every record scoped to it.

    Many child tables declare ForeignKey("company_profiles.id") without
    ON DELETE CASCADE, so dependents are deleted explicitly from leaves to root
    within the caller's transaction.
    """
    db.query(User).filter(User.active_company_id == company_id).update(
        {User.active_company_id: None}, synchronize_session=False
    )

    invoice_ids = _ids(db, Invoice.id, Invoice.company_id == company_id)
    payment_ids = _ids(db, Payment.id, Payment.company_id == company_id)
    credit_note_ids = _ids(db, CreditNote.id, CreditNote.company_id == company_id)
    quotation_ids = _ids(db, Quotation.id, Quotation.company_id == company_id)
    challan_ids = _ids(db, DeliveryChallan.id, DeliveryChallan.company_id == company_id)
    product_ids = _ids(db, Product.id, Product.company_id == company_id)
    buyer_ids = _ids(db, Buyer.id, Buyer.company_id == company_id)
    fy_ids = _ids(db, FinancialYear.id, FinancialYear.company_id == company_id)

    db.query(ProductSerial).filter(ProductSerial.company_id == company_id).update(
        {ProductSerial.purchase_invoice_id: None, ProductSerial.sales_invoice_id: None},
        synchronize_session=False,
    )
    db.query(ProductSerial).filter(ProductSerial.company_id == company_id).delete(synchronize_session=False)

    if payment_ids or invoice_ids:
        clauses = []
        if payment_ids:
            clauses.append(PaymentInvoiceAllocation.payment_id.in_(payment_ids))
        if invoice_ids:
            clauses.append(PaymentInvoiceAllocation.invoice_id.in_(invoice_ids))
        db.query(PaymentInvoiceAllocation).filter(or_(*clauses)).delete(synchronize_session=False)

    if credit_note_ids or invoice_ids:
        clauses = []
        if credit_note_ids:
            clauses.append(CreditNoteInvoiceRef.credit_note_id.in_(credit_note_ids))
        if invoice_ids:
            clauses.append(CreditNoteInvoiceRef.invoice_id.in_(invoice_ids))
        db.query(CreditNoteInvoiceRef).filter(or_(*clauses)).delete(synchronize_session=False)

    if credit_note_ids:
        db.query(CreditNoteItem).filter(
            or_(CreditNoteItem.credit_note_id.in_(credit_note_ids), CreditNoteItem.company_id == company_id)
        ).delete(synchronize_session=False)
    else:
        db.query(CreditNoteItem).filter(CreditNoteItem.company_id == company_id).delete(synchronize_session=False)
    db.query(CreditNote).filter(CreditNote.company_id == company_id).delete(synchronize_session=False)

    for model in (
        ShareLink,
        EmailLog,
        EwayBillTransporter,
        OAuthToken,
        OAuthAuthorizationCode,
        ApiKey,
    ):
        db.query(model).filter(model.company_id == company_id).delete(synchronize_session=False)

    if invoice_ids:
        db.query(InvoiceItem).filter(InvoiceItem.invoice_id.in_(invoice_ids)).delete(synchronize_session=False)
    db.query(Invoice).filter(Invoice.company_id == company_id).delete(synchronize_session=False)
    db.query(Payment).filter(Payment.company_id == company_id).delete(synchronize_session=False)

    if challan_ids:
        db.query(DeliveryChallanItem).filter(DeliveryChallanItem.challan_id.in_(challan_ids)).delete(
            synchronize_session=False
        )
    db.query(DeliveryChallan).filter(DeliveryChallan.company_id == company_id).delete(synchronize_session=False)

    if quotation_ids:
        db.query(QuotationItem).filter(QuotationItem.quotation_id.in_(quotation_ids)).delete(
            synchronize_session=False
        )
    db.query(Quotation).filter(Quotation.company_id == company_id).delete(synchronize_session=False)

    for model in (ProductionTransaction, BillOfMaterial, ProductBulkUpdate):
        db.query(model).filter(model.company_id == company_id).delete(synchronize_session=False)

    if product_ids:
        db.query(Inventory).filter(
            or_(Inventory.company_id == company_id, Inventory.product_id.in_(product_ids))
        ).delete(synchronize_session=False)
    else:
        db.query(Inventory).filter(Inventory.company_id == company_id).delete(synchronize_session=False)
    db.query(Product).filter(Product.company_id == company_id).delete(synchronize_session=False)

    if buyer_ids:
        db.query(LedgerAddress).filter(
            or_(LedgerAddress.company_id == company_id, LedgerAddress.ledger_id.in_(buyer_ids))
        ).delete(synchronize_session=False)
    else:
        db.query(LedgerAddress).filter(LedgerAddress.company_id == company_id).delete(synchronize_session=False)
    db.query(Buyer).filter(Buyer.company_id == company_id).delete(synchronize_session=False)

    if fy_ids:
        db.query(InvoiceSeries).filter(
            or_(InvoiceSeries.company_id == company_id, InvoiceSeries.financial_year_id.in_(fy_ids))
        ).delete(synchronize_session=False)
    else:
        db.query(InvoiceSeries).filter(InvoiceSeries.company_id == company_id).delete(synchronize_session=False)
    db.query(FinancialYear).filter(FinancialYear.company_id == company_id).delete(synchronize_session=False)

    for model in (CompanyAccount, CompanyTerm, SalesPerson, CompanyMembership):
        db.query(model).filter(model.company_id == company_id).delete(synchronize_session=False)

    db.query(CompanyProfile).filter(CompanyProfile.id == company_id).delete(synchronize_session=False)
    db.flush()
