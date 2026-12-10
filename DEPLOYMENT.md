# Deployment & Release Guide

This guide covers configuring and deploying every tier of **Q.I.L.T**: **Neon (Postgres + Auth)**, **Render (FastAPI Backend)**, **Vercel (React Web)**, and **Mobile (Android, iOS, iPadOS)**.

---

## 1. Database & Managed Auth (Neon)

1. **Create a Neon Project** with PostgreSQL 16.
   * Collect both connection strings:
     * **Pooled connection URL** → `DATABASE_URL` (used at runtime by FastAPI)
     * **Direct connection URL** → `MIGRATION_DATABASE_URL` (used for schema migrations)
2. **Provision Neon Managed Auth**:
   * Enable Email + Password login and Email Verification (OTP).
   * Copy the Auth Base URL (e.g. `https://<endpoint>.neonauth.<region>.aws.neon.tech/neondb/auth`) and its JWKS endpoint (`.../neondb/auth/.well-known/jwks.json`).
3. **Configure Google OAuth & Trusted Domains**:
   * In Neon Auth **OAuth Providers**, configure Google Client ID & Secret.
   * In Neon Auth **Trusted Domains**, add:
     * Production web origin: `https://q-i-l-t.vercel.app`
     * Custom mobile deep link scheme: `qiltmobile://`
     * Local dev URLs if needed (`http://localhost:5173`)

---

## 2. Backend API (Render Docker Service)

The repository includes [render.yaml](render.yaml) pointing at `backend/Dockerfile` with `/api/health` health checks.

### Required Environment Variables on Render
Set all `sync: false` variables in the Render dashboard (see [ENV.md](ENV.md) for detailed descriptions):

```env
ENVIRONMENT=production
DEBUG=false
DATABASE_URL=<neon-pooled-postgres-url>
MIGRATION_DATABASE_URL=<neon-direct-postgres-url>
SECRET_KEY=<32+-byte-random-hex>
SMTP_ENCRYPTION_KEY=<fernet-key>
NEON_AUTH_BASE_URL=https://<your-neon-auth>/neondb/auth
NEON_AUTH_JWKS_URL=https://<your-neon-auth>/neondb/auth/.well-known/jwks.json
PUBLIC_APP_BASE_URL=https://q-i-l-t.vercel.app
PUBLIC_API_BASE_URL=https://qiltb-api.onrender.com
CORS_ORIGINS=https://q-i-l-t.vercel.app
```

> **Note:** Native mobile clients (`iOS`/`iPadOS`/`Android`) talk directly to `/api/*` with `Authorization: Bearer <token>` and do not require CORS, while the Vercel browser client requires your web origin in `CORS_ORIGINS`.

---

## 3. Web Frontend (Vercel)

1. Import `Shazid08/Q.I.L.T` in Vercel with **Root Directory** set to `frontend`.
2. Build settings:
   * **Build Command**: `npm run build`
   * **Output Directory**: `dist`
3. Environment variables on Vercel:
   ```env
   VITE_API_BASE_URL=https://qiltb-api.onrender.com/api
   VITE_NEON_AUTH_URL=https://<your-neon-auth>/neondb/auth
   ```
4. Ensure SPA fallback routing is active (`frontend/vercel.json`) so `/login`, `/invoices`, `/s/:token`, and mobile OAuth handoff (`/login?mobile_redirect=...`) resolve cleanly.

---

## 4. Mobile & Tablet Releases (`mobile/`)

Always build/install with **`--release`** when distributing to real phones or tablets (debug builds require an active host debugger connection).

### Runtime URLs (`--dart-define`)
Defaults in [mobile/lib/core/config.dart](mobile/lib/core/config.dart) point to live production URLs (`https://qiltb-api.onrender.com/api`, `https://q-i-l-t.vercel.app`, Neon Auth). Override them for staging or local servers at build time:

```bash
flutter build apk --release \
  --dart-define=API_BASE_URL=https://your-api.example.com/api \
  --dart-define=APP_ORIGIN=https://your-web.example.com \
  --dart-define=NEON_AUTH_URL=https://your-neon-auth/neondb/auth
```

### Android (Phone & Tablet)
* **Direct USB install**:
  ```bash
  cd mobile
  flutter devices
  flutter run --release -d <ANDROID_DEVICE_ID>
  ```
* **Standalone APK** (sideload / share via Drive or WhatsApp):
  ```bash
  cd mobile
  flutter build apk --release
  # Output: mobile/build/app/outputs/flutter-apk/app-release.apk
  ```
* **Google Play Store App Bundle (`.aab`)**:
  Create a release keystore and `mobile/android/key.properties`, then run:
  ```bash
  flutter build appbundle --release
  ```

### iPhone (iOS) & iPad (iPadOS)
Xcode is configured for Universal iPhone + iPadOS delivery (`TARGETED_DEVICE_FAMILY = "1,2"` in `mobile/ios/Runner.xcodeproj/project.pbxproj`).

1. **One-time signing setup**:
   ```bash
   open mobile/ios/Runner.xcworkspace
   ```
   * Press `⌘ + 1` → click the top **`Runner`** project item → click **`Runner`** under **TARGETS** → **Signing & Capabilities**.
   * Select your Apple ID under **Team** (free Personal Team works for 7-day USB installs; paid Apple Developer Program enables TestFlight & App Store).
   * If Xcode reports bundle identifier conflicts, assign a unique identifier (keep the `qiltmobile` URL scheme intact for OAuth callbacks).
2. **On the iPhone / iPad**:
   * Enable **Settings → Privacy & Security → Developer Mode** and tap **Trust This Computer** when connected via USB.
3. **Install standalone release build**:
   ```bash
   cd mobile
   flutter devices
   flutter run --release -d <IOS_OR_IPAD_DEVICE_ID>
   ```
   *(If using a free Apple ID, trust the developer certificate once on-device at **Settings → General → VPN & Device Management**.)*
4. **TestFlight / App Store distribution**:
   ```bash
   cd mobile
   flutter build ipa --release
   ```
   Upload the `.ipa` from `mobile/build/ios/ipa/` using Xcode Organizer or Apple's **Transporter** app.

---

## 5. Verification Checklist After Any Release

1. `GET https://<api-host>/api/health` returns `200 OK`.
2. Web login (Email/Password + Google OAuth) redirects cleanly and loads Company Dashboard.
3. Mobile Google OAuth launches system browser (`qiltmobile://auth-callback`) and returns to active workspace.
4. Create Sales Invoice, Quotation, Proforma Invoice, Convert Quotation → Invoice, and verify PDF download/share on both phone and iPad.
