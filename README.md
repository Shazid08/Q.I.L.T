<div align="center">

<img src="frontend/public/qilt-wordmark.png" alt="Q.I.L.T logo" height="72">

# Q.I.L.T — GST Billing, Inventory & Accounting

Full-stack GST billing, inventory, accounting, and tax compliance suite across **Web**, **API**, **Android**, **iOS**, and **iPadOS**.

</div>

---

## Documentation Index

| Document | Coverage |
|----------|----------|
| **[ARCHITECTURE.md](ARCHITECTURE.md)** | System topology, Neon Auth & Google OAuth (web + mobile handoff), multi-company isolation, backend routes, web & mobile structure |
| **[DEPLOYMENT.md](DEPLOYMENT.md)** | Deploying Neon Postgres/Auth, Render FastAPI backend, Vercel web frontend, Android APK/Play Store, and iOS/iPadOS physical device & TestFlight builds |
| **[mobile/README.md](mobile/README.md)** | Flutter mobile & tablet app guide (`qilt_mobile`): screens, `--dart-define` config, deep linking, iPadOS layout, theme, icons, and testing |
| **[DOCKER.md](DOCKER.md)** | Running the full local Docker Compose stack (Postgres, FastAPI, Vite/Nginx) |
| **[ENV.md](ENV.md)** | Complete environment variable reference for backend, web, and Docker |

---

## Repository Layout

```text
Q.I.L.T/
├── backend/            # FastAPI + SQLAlchemy 2.0 + WeasyPrint PDF + MCP server
├── frontend/           # React 18 + TypeScript + Vite + Tailwind web application
├── mobile/             # Flutter app for Android, iPhone (iOS), and iPad (iPadOS)
├── render.yaml         # Render production web service blueprint (Docker)
├── docker-compose.yml  # Local dev/prod Docker orchestration
├── ARCHITECTURE.md     # End-to-end system & auth architecture
├── DEPLOYMENT.md       # Cloud & device release playbook
├── DOCKER.md           # Docker Compose runbook
└── ENV.md              # Environment variables reference
```

---

## Core Capabilities

* **GST Billing & Documents**: Sales Invoices, Purchase Bills, Composition Dealer Bills of Supply, Quotations, Proforma Invoices (with one-tap conversion to Sales Invoice), Credit & Debit Notes, Delivery Challans, Monthly Recurring Bills, and E-Way Bill JSON generation.
* **GST Compliance**: GSTIN & HSN/SAC validation, automatic CGST+SGST vs. IGST splitting by Place of Supply, TCS & TDS withholding, Tax Ledger, GSTR-1 (JSON/CSV/PDF), and GSTR-3B worksheet.
* **Inventory & Manufacturing**: Real-time stock tracking, decimal units, individual serial/IMEI tracking, bulk CSV import/export, and Bills of Materials (BOM) production runs.
* **Accounting & Payments**: Party Ledgers (Customers & Suppliers), Day Book, Cash & Bank accounts, Payment/Receipt allocations, Invoice Dues & Ageing, public share links with Pay-by-UPI QR codes, and SMTP email delivery.
* **Multi-Company, Teams & AI**: Unlimited branch/company profiles (scoped via `X-Company-Id`), Financial Year isolation, Admin/Manager/Staff permissions, API keys, scheduled encrypted backups, and a built-in Model Context Protocol server (`/mcp`).
* **Native Mobile & Tablet (`mobile/`)**: Flutter client for Android, iOS, and Universal iPadOS featuring biometric/secure token storage, Google OAuth (`qiltmobile://auth-callback`), inline Quick Add Customer/Product in invoice/quotation composers, PDF/link sharing (with iPadOS popover anchoring), adaptive `NavigationRail` on iPadOS, and synced Light/Dark themes.

---

## Tech Stack

| Layer | Technology |
|-------|-----------|
| **Backend API** | Python 3.11, FastAPI, SQLAlchemy 2.0, Pydantic 2, WeasyPrint PDF |
| **Web Frontend** | React 18, TypeScript 5, Vite 5, Tailwind CSS 3, TanStack Query 5, Zustand |
| **Mobile & Tablet** | Flutter (Dart SDK ^3.12), Riverpod 3, GoRouter 18, Dio, FlutterSecureStorage, `flutter_web_auth_2`, `share_plus` |
| **Database & Auth** | PostgreSQL 16 (Neon Serverless Postgres), Neon Managed Better Auth + Google OAuth |
| **Deployment** | Render (Backend Docker), Vercel (Web), APK / App Store / TestFlight (Mobile) |

---

## Quick Start

### 1. Local Docker Stack (Web + API + Postgres)

```bash
cp .env.example .env
make dev       # Start Postgres, FastAPI (--reload on :8000), and Vite (:5173)
# OR
make prod      # Production Nginx + FastAPI + Postgres profile
```

See [DOCKER.md](DOCKER.md) and [ENV.md](ENV.md) for all container and environment options.

### 2. Mobile App (Android, iOS & iPadOS)

```bash
cd mobile
flutter pub get
flutter analyze && flutter test
flutter run                     # Targets live Render API + Neon Auth by default
```

Override endpoints at build/run time with `--dart-define`:

```bash
flutter run \
  --dart-define=API_BASE_URL=http://127.0.0.1:8000/api \
  --dart-define=APP_ORIGIN=http://localhost:5173
```

See [mobile/README.md](mobile/README.md) for iOS/iPadOS Simulator setup, Android APK builds, and physical device deployment.

---

## Testing

```bash
# Backend tests
cd backend && pytest

# Web unit & UI tests
cd frontend && npm test

# Mobile static analysis & widget/unit tests
cd mobile && flutter analyze && flutter test
```
