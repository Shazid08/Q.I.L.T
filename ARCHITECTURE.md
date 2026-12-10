# System Architecture

**Q.I.L.T** is a multi-tenant GST billing, inventory, and double-entry accounting platform composed of three client/service tiers backed by PostgreSQL and Neon Auth.

---

## High-Level Topology

```mermaid
flowchart LR
  Web["Web App\nReact + Vite\n(frontend/)"] -->|"HTTPS /api/*"| API["FastAPI Backend\nPython 3.11 + SQLAlchemy\n(backend/)"]
  Mobile["Flutter App\nAndroid · iOS · iPadOS\n(mobile/)"] -->|"HTTPS /api/* + Bearer JWT"| API
  Web -->|"Better Auth SDK"| NeonAuth["Neon Managed Better Auth\n(Email + OTP + Google OAuth)"]
  Mobile -->|"HTTPS Auth + ASWebAuth / Custom Tab"| NeonAuth
  Mobile -.->|"OAuth Handoff\nqiltmobile://auth-callback"| Web
  API -->|"JWKS Verification (EdDSA / RS256)"| NeonAuth
  API -->|"Pooled SQL (psycopg)"| DB["PostgreSQL 16\n(Neon Serverless DB)"]
```

---

## 1. Authentication & Identity Architecture

Q.I.L.T supports two seamless credential paths validated by [backend/src/api/routes/auth.py](backend/src/api/routes/auth.py) and `backend/src/core/security.py`:

### A. Neon Managed Better Auth (Primary Cloud Auth)
1. **Email + Password / Email OTP**:
   * Web (`frontend/`) and Mobile (`mobile/lib/core/neon_auth_client.dart`) sign in or register directly against `NEON_AUTH_URL` (`.../neondb/auth`).
   * Email verification uses 6-digit OTP codes (`email-otp/send-verification-otp`, `email-otp/verify-email`).
2. **Google OAuth (Web)**:
   * Neon Auth executes the Google OAuth PKCE/state exchange and returns the authenticated session to `https://q-i-l-t.vercel.app`.
   * The web app retrieves a Neon JWT via `/get-session` + `/token` and sends `Authorization: Bearer <token>` to `/api/auth/neon/exchange` (or directly on `/api/*` requests).
3. **Google OAuth (Mobile — iOS / iPadOS / Android)**:
   * `mobile/lib/core/neon_auth_client.dart` launches `flutter_web_auth_2` opening:
     ```text
     <APP_ORIGIN>/login?mobile_redirect=qiltmobile://auth-callback
     ```
   * The web login page completes Google OAuth with Neon Auth, detects `mobile_redirect=qiltmobile://...`, and redirects back to the native app with `?token=<jwt>` (short-circuiting cleanly back into the app via `ASWebAuthenticationSession` on iOS/iPadOS or Chrome Custom Tabs on Android).
   * [mobile/lib/providers/app_providers.dart](mobile/lib/providers/app_providers.dart) exchanges the token with `/api/auth/neon/exchange` and stores credentials inside encrypted OS storage (`flutter_secure_storage`).
4. **Backend JWKS Verification & Shadow User Sync**:
   * The backend verifies Neon JWT signatures via `NEON_AUTH_JWKS_URL` (supporting EdDSA/RS256) and maps the Neon user (creating/syncing the local `users` record, default `company_profiles`, and role permissions) to the internal workspace session.

### B. Native / Local JWT Auth
* When deploying offline or in standalone Docker without Neon Auth, `/api/auth/login` and `/api/auth/register` issue HS256 access tokens (`ACCESS_TOKEN_EXPIRE_MINUTES`) signed with `SECRET_KEY`.

---

## 2. Multi-Company & Financial Year Scoping

* **Company Context (`X-Company-Id`)**: Every API request (except auth/company creation) carries an active company ID (`X-Company-Id` header) resolved by `get_active_company`. Users can hold multiple businesses (`company_profiles`) with optional display `nickname`, distinct GSTINs, invoice numbering series, currency, and composition-dealer flags.
* **Financial Years (`financial_years`)**: Invoices, vouchers, and dashboard metrics filter cleanly by financial year (`apr-mar` defaults in India, configurable per company).

---

## 3. Backend Modules (`backend/src/`)

All routes mount under `/api` (plus `/s/{token}` public share links, `/.well-known/*`, and `/mcp` for Model Context Protocol clients):

| Domain | Route Files | Responsibilities |
|--------|-------------|------------------|
| **Auth & Team** | `auth.py`, `users.py`, `api_keys.py`, `oauth.py` | Local & Neon JWT exchange, RBAC (Admin/Manager/Staff), API keys, OAuth consent |
| **Company & Setup** | `company.py`, `company_accounts.py`, `financial_years.py`, `invoice_series.py`, `sales_persons.py`, `smtp.py` | Company GSTIN/bank/branding, numbering series, financial years, encrypted SMTP |
| **Billing & Vouchers** | `invoices.py`, `quotations.py`, `credit_notes.py`, `delivery_challans.py`, `eway_bill.py` | Sales & Purchase invoices, Quotations & Proforma Invoices (`/convert`, `/conversion-draft`), Credit/Debit Notes, Delivery Challans, PDF generation (WeasyPrint) |
| **Tax & Compliance** | `gstr3b.py`, `tax_withholding.py`, `tcs_reports.py`, `tds.py` | CGST/SGST/IGST splits, Composition Bills of Supply, GSTR-1 & GSTR-3B exports, TDS/TCS |
| **Inventory & BOM** | `products.py`, `inventory.py`, `serials.py`, `bom.py`, `product_bulk_updates.py` | SKU/HSN catalog, decimal stock ledger, serial/IMEI tracking, BOM production runs |
| **Ledgers & Cashflow** | `ledgers.py`, `payments.py`, `dashboard.py`, `analytics.py` | Customer/Supplier ledgers, Payment/Receipt allocations, Day Book, ageing & KPI analytics |
| **Sharing & Ops** | `public_share.py`, `share.py`, `email.py`, `email_logs.py`, `backups.py`, `shortcuts.py` | Tokenized invoice/quotation links with UPI QR codes, SMTP mailing, encrypted backups |

---

## 4. Web Frontend (`frontend/src/`)

* **Routing & State**: React 18 SPA with React Router, TanStack Query (`@tanstack/react-query`) for server cache invalidation, and Zustand stores for session/company context.
* **Styling & Themes**: CSS custom-property token system in `frontend/src/styles.css` supporting Executive Navy light mode and Obsidian dark mode.
* **Domain Pages**: Dashboard, Invoices & Quotations, Inventory/BOM/Serials, Party Ledgers & Payments, Reports (GSTR-1, GSTR-3B, TDS/TCS, Day Book), Public Share viewer, and Settings (Company, Series, SMTP, MCP/API Keys, Backups).

---

## 5. Mobile & Tablet Client (`mobile/lib/`)

* **State & Networking**: Riverpod 3 (`StateNotifier` + `FutureProvider`) paired with Dio (`ApiClient`) automatically injecting `Authorization: Bearer <token>` and `X-Company-Id` headers.
* **Navigation (`GoRouter`)**:
  * Auth guard redirects cleanly across `/splash`, `/login`, `/register`, `/setup-company`, and authenticated tabs.
  * Adaptive shell (`_AppShell`): bottom `NavigationBar` on phones (`< 720pt`) and left `NavigationRail` sidebar on tablets/iPadOS (`>= 720pt`, expanded labels at `>= 1040pt`).
* **Composers & Validation**:
  * **Invoice Composer** (`invoice_composer_screen.dart`): Sales/Purchase bills, automatic Composition Bill of Supply detection, inline Quick Add Customer/Supplier & Product, GST slabs (`0%`–`40%`, default `18%`), tax-inclusive & round-off math.
  * **Quotation & Proforma Composer** (`quotation_composer_screen.dart`) & **Detail** (`quotation_detail_screen.dart`): Segmented Quotation / Proforma switcher (locked during `PUT` edits because backend `QuotationUpdate` uses `extra="forbid"`), one-tap conversion via `GET /quotations/{id}/conversion-draft` → `POST /quotations/{id}/convert`, status actions, PDF & public-link sharing.
* **Cross-Platform Native Integrations**:
  * Secure credential storage (`flutter_secure_storage` backed by iOS Keychain & Android EncryptedSharedPreferences/Keystore).
  * iOS/iPadOS `UIActivityViewController` popover anchoring (`FileShareService.originFromContext` + non-zero `defaultShareOrigin`).
  * Vector-derived Q.I.L.T App Icons (`AppIcon.appiconset` opaque RGB PNGs for iPhone/iPad + Android `mipmap-*` launcher icons).
