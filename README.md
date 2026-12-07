<div align="center">

<img src="frontend/public/qilt-wordmark.png" alt="Q.I.L.T logo" height="72">

# Q.I.L.T — GST Billing, Inventory & Accounting

Make GST invoices, Bills of Supply, quotations, credit notes, delivery challans, track stock and party ledgers, collect payments by UPI, and export GSTR-1 & GSTR-3B reports.

</div>

---

## Core Capabilities

* **GST Billing & Documents**: Sales & Purchase invoices, Composition Dealer Bills of Supply, Quotations / Proforma invoices, Credit & Debit Notes, Delivery Challans, Monthly Recurring Bills, and E-Way Bill JSON generation.
* **GST Compliance**: GSTIN & HSN/SAC validation, CGST/SGST vs. IGST splitting by Place of Supply, TCS & TDS withholding, Tax Ledger, GSTR-1 (JSON/CSV/PDF), and GSTR-3B worksheet.
* **Inventory & Manufacturing**: Real-time stock tracking, decimal units, individual serial/IMEI tracking, bulk CSV import/export, and Bills of Materials (BOM) production runs.
* **Accounting & Payments**: Party Ledgers, Day Book, Cash & Bank accounts, Payment/Receipt allocations, Invoice Dues & Ageing, public share links with Pay-by-UPI QR codes, and SMTP email delivery.
* **Teams, Multi-Company & AI**: Multiple companies, Admin/Manager/Staff roles, API keys, scheduled encrypted backups, and a built-in MCP server (`/mcp`).

## Tech Stack

| Layer | Technology |
|-------|-----------|
| **Backend** | Python 3.11, FastAPI, SQLAlchemy 2.0, Pydantic 2 |
| **Frontend** | React 18, TypeScript 5, Vite 5, Tailwind CSS 3, TanStack Query 5, Zustand |
| **Database** | PostgreSQL 16 |
| **PDF** | WeasyPrint |
| **Testing** | Vitest, pytest, Playwright |

## Quick Start (Docker)

```bash
# Start development stack (Postgres, FastAPI, Vite)
make dev

# Or start production stack
make prod
```

See [DOCKER.md](DOCKER.md) and [ENV.md](ENV.md) for configuration details.
