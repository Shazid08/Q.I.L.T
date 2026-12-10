# Q.I.L.T Mobile (Android · iOS · iPadOS)

Native Flutter companion application for **Q.I.L.T**, talking directly to the Q.I.L.T FastAPI backend and Neon Managed Auth.

---

## Supported Platforms

| Platform | Target / Support | Notes |
|----------|------------------|-------|
| **Android** | `minSdk 23+` (Android 6.0+) | Phones & tablets; Custom Tabs for Google OAuth; standalone APK / AAB |
| **iOS** | Universal target (`1`) | iPhone support; `ASWebAuthenticationSession` OAuth; Keychain secure token storage |
| **iPadOS** | Universal target (`2`) | All 4 orientations (`Info.plist`), adaptive `NavigationRail` sidebar, 3/4-column KPI grids, `sharePositionOrigin` popover anchoring |

---

## App Modules & Screen Map

```text
mobile/lib/
├── main.dart                                  # App root + ThemeMode binding
├── core/
│   ├── config.dart                            # --dart-define URLs & normalization
│   ├── api_client.dart                        # Dio HTTP client, JWT & X-Company-Id injection, file download
│   ├── neon_auth_client.dart                  # Neon Auth sign-in, OTP verification, Google OAuth handoff
│   ├── storage.dart                           # Encrypted token/company storage + theme persistence
│   ├── theme.dart                             # Unified Executive Navy / Cobalt / Indigo light & dark themes
│   └── formatters.dart                        # Currency, date, quantity & GST helpers
├── models/models.dart                           # Typed DTOs (User, Company, Dashboard, Invoice, Quotation, Ledger, Product, Payment, Reports)
├── providers/app_providers.dart               # Riverpod state (AuthState, Company switching, Financial Years, ThemeMode)
├── router/app_router.dart                     # GoRouter guards + Phone NavigationBar / iPadOS NavigationRail shell
├── services/file_share_service.dart           # PDF/CSV download + OS share sheet (with iPadOS popover bounds)
├── widgets/
│   ├── common.dart                            # CompanySwitcherButton, MetricCard, StatusPill, Empty/Error views
│   └── quick_create_dialogs.dart              # Inline Quick Add Customer/Supplier & Product dialogs
└── screens/
    ├── auth/                                  # LoginScreen, RegisterScreen (OTP + Google OAuth)
    ├── dashboard/                             # Overview KPIs, FY switcher, monthly summary, top products
    ├── invoices/                              # InvoicesHubScreen (Invoices/Quotations/Challans/Credit Notes),
    │                                          # InvoiceComposerScreen, InvoiceDetailScreen
    ├── quotations/                            # QuotationComposerScreen, QuotationDetailScreen (Convert to Invoice)
    ├── ledgers/                               # Customers & Suppliers directory + party quick add
    ├── catalogue/                             # Stock items catalog + stock status pills
    ├── payments/                              # Receipts & Supplier Payments recording
    ├── reports/                               # GSTR-1, GSTR-3B, Invoices CSV & Trial Balance exports
    └── settings/                              # CompanySetupScreen, Company Profile editor, Theme switcher, Sign out
```

---

## Key Mobile Features

* **Authentication & Onboarding**: Email/password sign-in & signup, 6-digit Neon Email OTP verification, Google OAuth via `qiltmobile://auth-callback`, and first-run Company Setup wizard.
* **Multi-Company & Financial Years**: Switch between companies (`displayName` prefers non-blank `nickname`) and toggle active Financial Years directly from the app bar.
* **Sales Invoices & Purchase Bills**:
  * Voucher toggle, Composition Dealer Bill of Supply auto-handling, GST slabs (`0`, `0.25`, `3`, `5`, `12`, `18` default, `28`, `40`), tax-inclusive & round-off options.
  * Inline **New Customer/Supplier** and **New Product** creation directly from inside the composer.
  * Payment/Receipt recording, edit, cancel/restore, PDF share, and public share link with Pay-by-UPI QR.
* **Quotations & Proforma Invoices**:
  * Dedicated `QuotationComposerScreen` and `QuotationDetailScreen` supporting both `quotation` and `proforma` documents, validity dates, filter chips (`All` / `Quotations` / `Proforma Invoices`), status transitions (`Accept` / `Decline` / `Cancel`), and one-tap **Convert to Sales Invoice** (`/quotations/{id}/conversion-draft` → `/quotations/{id}/convert`).
* **iPadOS Adaptive UX**:
  * Widths `>= 720pt` render a left `NavigationRail` sidebar (expanding labels at `>= 1040pt`); phones render a bottom `NavigationBar`.
  * Dashboard KPI grid scales dynamically between 2, 3, and 4 columns.
  * `SharePlus` calls pass a non-zero `sharePositionOrigin` so iPadOS popovers never throw `UIPopoverPresentationController` exceptions.

---

## Configuration (`--dart-define`)

Defaults in `lib/core/config.dart`:

| Flag | Default | Purpose |
|------|---------|---------|
| `API_BASE_URL` | `https://qiltb-api.onrender.com/api` | FastAPI backend origin (bare origins auto-normalize to `/api`) |
| `APP_ORIGIN` | `https://q-i-l-t.vercel.app` | Web host used for Google OAuth mobile redirect handoff |
| `NEON_AUTH_URL` | Configured Neon Auth URL | Neon Managed Better Auth endpoint |

Override during run or build:

```bash
flutter run \
  --dart-define=API_BASE_URL=http://127.0.0.1:8000/api \
  --dart-define=APP_ORIGIN=http://localhost:5173
```

---

## Development, Testing & Running

### Static Analysis & Tests

```bash
cd mobile
flutter pub get
flutter analyze
flutter test
```

### Run on iPhone / iPadOS Simulator (macOS)

```bash
open -a Simulator
xcrun simctl list devices available        # Pick an iPhone or iPad simulator UUID
flutter run -d <SIMULATOR_UUID>
```

### Push Release Builds to Physical Devices

> Always pass `--release` for standalone device installs so the app works after unplugging USB.

* **Android**:
  ```bash
  flutter devices
  flutter run --release -d <ANDROID_DEVICE_ID>
  # Or build standalone APK:
  flutter build apk --release
  ```
* **iPhone & iPad**:
  1. Open `ios/Runner.xcworkspace` in Xcode (`⌘+1` → select top `Runner` → Target `Runner` → **Signing & Capabilities** → select your Apple ID **Team**).
  2. Enable **Developer Mode** on the device and trust the computer.
  3. Install release build:
     ```bash
     flutter run --release -d <IOS_OR_IPAD_DEVICE_ID>
     ```

---

## App Icon Assets

App icons are derived from `frontend/public/favicon.svg` / `qilt-logo.png` (`#0F172A` Navy background, `#FFFFFF` geometric Q mark, `#3367A8` diagonal tail):
* **iOS & iPadOS**: `ios/Runner/Assets.xcassets/AppIcon.appiconset/` (15 opaque RGB PNGs with `hasAlpha: no`, 20pt through 1024pt marketing icon).
* **Android**: `android/app/src/main/res/mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png`.
