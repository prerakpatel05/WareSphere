# WareSphere — Warehouse Management System

WareSphere is a real-time **Flutter + Firebase + Node.js/Express** Warehouse Management System built around role-based Admin and Worker workflows, designed to operate cleanly on the **Firebase Spark (free) tier**.

---

## Overview

WareSphere synchronizes warehouse tasks, stock levels, storage zones, fleet movements, worker onboarding, live worker presence, activity audit trails, and 1-to-1 messaging across devices using Cloud Firestore real-time listeners, backed by Firestore security rules and a local Express + Firebase Admin companion service.

### Key Capabilities

- **Authentication & Onboarding:** Email/Password sign-in, worker self-registration, and Phone OTP sign-in/account linking (`+91` default) with Admin onboarding gates (`pending`, `active`, `inactive`).
- **Role-Based Security:** Client access enforced via [firestore.rules](firestore.rules) with server timestamps and atomic multi-document writes for tasks, alerts, inventory adjustments, dispatches, and audit logs.
- **Local Express API & Push Notifications:** Authenticated REST reporting endpoints and automated Firestore-triggered FCM notifications without requiring Cloud Functions or Blaze billing.

---

## Workflows

### Admin Workflow

1. **Sign In & Overview:** Active admins open the **Warehouse Overview** dashboard displaying the current date, compact **Today's Operations** metrics (`Due Today`, `Overdue Tasks`, `Online Workers`, `Low Stock`), a conditional **Needs Attention** card (overdue tasks, low stock, pending approvals), **Operations Command** KPIs, quick creation actions, live **Warehouse Snapshot** counts, recent tasks/activity, and low-stock alerts.
2. **Bottom Navigation (`6` Tabs):**
   - **Home:** Live dashboard overview and quick entry points.
   - **Employees:** Live worker presence monitor (`Active now` vs `Last seen`), heartbeat expiry, and worker-scoped task view.
   - **Analytics:** Time-filtered (`Today`, `7 Days`, `30 Days`, `All Time`) task doughnut, completion trend line chart, worker productivity bars, inventory health bar chart, presence summary, and REST API reports.
   - **Activity:** Filterable audit log (`All`, `Task`, inventory, zones, vehicles, etc.) recording atomic events with server timestamps.
   - **Messages:** Admin–worker conversation list with live unread counts and read receipts.
   - **Profile:** Account summary, linked phone credential status, appearance toggle, and sign-out.
3. **Side Drawer (`7` Operational Modules + Theme & Logout):**
   - **Tasks:** Create, assign/reassign to active workers, filter (`Due Today`, `Overdue Tasks`, status), view details, and collaborate via comments.
   - **Inventory:** Search/filter products (including `Low Stock` filter), add/edit SKUs, and apply atomic stock adjustments that prevent negative stock.
   - **Zones:** Create/edit zones and monitor distinct-SKU occupancy bars.
   - **Vehicles / Inbound / Outbound:** Register fleet vehicles, create inbound/outbound orders, and record single-use arrivals/departures with transactions.
   - **Workers:** Review and approve `Pending`, deactivate `Active`, or reactivate `Inactive` worker accounts.

### Worker Workflow

1. **Onboarding & Status Gate:** Newly registered email or phone workers start in `pending` state (`AccountStatusScreen`) until approved by an Admin; live profile listeners immediately unlock the worker workspace upon approval or revoke access on deactivation.
2. **Assigned Tasks & Progress:** Workers see only tasks containing their Firebase Auth UID in `assignedWorkerIds`, update progress/status, and exchange comments.
3. **Find Item & Zones:** Live read-only item locator with stock/zone details and SKU-based zone occupancy view.
4. **Alerts, Chat & Presence:** Real-time task assignment alerts with unread badges, 1-to-1 chat with Admins, and foreground/background presence heartbeats.

---

## Tech Stack

- **Mobile App:** Flutter (`Dart SDK >=3.1.0 <4.0.0`, tested on Flutter `3.13.6` / Dart `3.1.3`)
  - State management: `provider`
  - UI & Charts: Material 3 custom charcoal navy & mustard theme (`google_fonts` Inter), `fl_chart`
  - Firebase client SDKs: `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_messaging`
  - Notifications & HTTP: `flutter_local_notifications`, `http`, `intl`, `uuid`, `shared_preferences`, `image_picker`
- **Backend Companion (`/backend`):** Node.js (`>=18.0.0`), `express`, `firebase-admin`, `cors`, `helmet`, `express-rate-limit`, `dotenv`
- **Database & Security:** Cloud Firestore + [firestore.rules](firestore.rules)

---

## Architecture

```text
wms/
├── lib/
│   ├── main.dart                  # App entry point, Provider wiring & auth/notification bindings
│   ├── theme.dart                 # WareSphere charcoal navy & mustard design system (light & dark)
│   ├── firebase_options.dart      # FlutterFire client options
│   ├── models/                    # Task, Product, Zone, User, Vehicle, Inbound/Outbound, Chat, Alert, Presence, ActivityLog
│   ├── providers/                 # Live Firestore stream providers, presence heartbeat, API reports & theme state
│   ├── screens/                   # Admin, Worker, Auth/OTP, Analytics, Operations, Chat, Alerts & Profile UI
│   ├── services/                  # ApiClient (Bearer token REST client) & PushNotificationService (FCM + local channels)
│   ├── widgets/                   # Reusable cards, drawer, charts helpers, phone OTP panel & badges
│   └── utils/                     # Formatters, constants & validators
├── backend/
│   ├── src/
│   │   ├── app.js / server.js     # Express app setup & HTTP server startup
│   │   ├── config.js              # Environment variable config
│   │   ├── firebase.js            # Firebase Admin SDK initialization (external service account JSON)
│   │   ├── middleware/            # Firebase ID token verification, role checks, timeouts & error handler
│   │   ├── routes/api.js          # /api/health, /api/dashboard, /api/inventory/low-stock, /api/workers/:uid/performance, /api/reports/tasks
│   │   └── services/              # warehouseService.js & notificationWorker.js (Firestore listeners -> FCM)
│   ├── test/                      # Node API & push worker unit tests (node:test + supertest)
│   ├── postman/                   # Postman collection for API verification
│   └── .env.example               # Placeholder backend environment configuration
├── test/                          # Flutter unit & widget test suite
├── firestore.rules                # Firestore security rules for users, tasks, inventory, zones, chat, alerts, logs & presence
├── firebase.json                  # Firebase CLI configuration pointing to firestore.rules
└── run-waresphere.cmd             # Windows dev launcher (D: build caches, backend start, adb reverse, flutter run)
```

> **Local Services & Phone OTP Note:**
> - **Express API & Notification Worker:** The `/backend` Express server and `NotificationWorker` run **locally on your development machine** (using `adb reverse tcp:4000 tcp:4000` for USB-connected Android devices) rather than deployed cloud hosting or Cloud Functions, keeping the Firebase project on the free **Spark** plan.
> - **Phone OTP Testing:** Firebase Phone Authentication was verified using **Firebase Authentication's official fictional test phone numbers** configured in the Firebase Console so OTP flows work cleanly during development without sending real SMS or enabling billing.

---

## Local Setup

### 1. Prerequisites

- Flutter SDK (`3.13.6` / Dart `3.1.x` compatible)
- Node.js `>=18.0.0`
- Android SDK & ADB (for physical device / emulator runs)
- Firebase project (`waresphere-dev`) with:
  - Email/Password and Phone Auth providers enabled (plus fictional test phone numbers in Firebase Console)
  - Android app (`com.waresphere.app`) SHA-1/SHA-256 registered and `android/app/google-services.json` present
  - Deployed `firestore.rules`

### 2. Configure the Local Backend

Keep all credentials **outside** this repository:

```powershell
cd backend
npm install
copy .env.example .env
```

Edit `backend/.env` and set `FIREBASE_SERVICE_ACCOUNT_PATH` to the absolute path of your Firebase Admin SDK JSON file stored **outside** the repository (for example `D:\WareSphereBuild\secrets\waresphere-dev-adminsdk.json`), then start the backend:

```powershell
npm start
```

The API listens on `http://127.0.0.1:4000` (`GET /api/health`) and starts the Firestore FCM notification worker listeners.

### 3. Run the Flutter App

Install Dart dependencies and launch on a connected Android device:

```powershell
flutter pub get
```

On Windows with an ADB-connected Android device (`adb reverse tcp:4000 tcp:4000`), you can use `run-waresphere.cmd` (configured to store caches on `D:\WareSphereBuild`, start the local backend if needed, set ADB reverse port forwarding, and run Flutter) or run manually:

```powershell
adb reverse tcp:4000 tcp:4000
flutter run
```

---

## Verification & Test Commands

Run static analysis, Flutter widget/unit tests, and Node.js backend tests locally:

```powershell
# Flutter static analysis
flutter analyze --no-fatal-infos

# Flutter unit and widget tests
flutter test --concurrency=2

# Backend REST API and notification worker tests
cd backend
npm test
```
