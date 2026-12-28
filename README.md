<div align="center">
  <img src="assets/images/app_logo.png" alt="Kiran's POS Logo" width="96" height="96" />
  <h1>Kiran's POS — Multi-Store Kirana POS SaaS</h1>
  <p>
    <strong>Open-source Flutter Web &amp; Android POS system with instant barcode billing, dynamic UPI QR, real-time Khata sync, WhatsApp receipts, 20 themes, and a dedicated Super Admin Web Panel.</strong>
  </p>

  <p>
    <a href="https://kirans-pos.vercel.app/">
      <img src="https://img.shields.io/badge/Live%20Store%20App-Vercel-000000?style=for-the-badge&logo=vercel&logoColor=white" alt="Live Store App" />
    </a>
    <a href="https://kirans-pos.vercel.app/admin/">
      <img src="https://img.shields.io/badge/Live%20Admin%20Panel-Vercel-10B981?style=for-the-badge&logo=vercel&logoColor=white" alt="Live Admin Panel" />
    </a>
    <img src="https://img.shields.io/badge/Database-Supabase-3ECF8E?style=for-the-badge&logo=supabase&logoColor=white" alt="Supabase" />
    <img src="https://img.shields.io/badge/Flutter-3.27+-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/License-MIT-10B981?style=for-the-badge" alt="MIT License" />
  </p>
</div>

## 🌐 Live Deployment (Vercel + Supabase)
- **Store POS App:** https://kirans-pos.vercel.app/
- **Super Admin Panel:** https://kirans-pos.vercel.app/admin/
- **Backend & Database:** Vercel Serverless Functions (`/api/*`) + Supabase Postgres (`ap-south-1`)

---

## 📸 Screenshots

<div align="center">
  <img src="web/og-preview.png" alt="Kiran's POS Overview" width="100%" />
</div>

<br />

| Dynamic UPI QR Checkout | Real-Time Khata Ledger | Super Admin Web Panel |
| :---: | :---: | :---: |
| <img src="assets/screenshots/pos_upi_qr.jpg" alt="Dynamic UPI QR" width="260" /> | <img src="assets/screenshots/khata_ledger.jpg" alt="Khata Ledger" width="260" /> | <img src="assets/screenshots/super_admin_dashboard.jpg" alt="Super Admin Panel" width="260" /> |

---

## ✨ Key Features

### 🛒 Store POS App (Flutter Web & Android)
- **Fast Barcode Billing & Product Catalog**: Scan product barcodes via camera (`ZBar` / `barcode_engine.js` lazy-loaded on Web) or add products with custom pricing and images.
- **Dynamic UPI QR Checkout**: Store owners can set their own UPI ID in **Profile**; checkout automatically generates a scannable NPCI-compliant UPI QR code (`upi://pay?...`) with the exact bill amount.
- **Split Payment & Digital Khata**: Accept partial Cash/UPI payments at checkout and automatically record the remaining balance in the customer's **Khata** (credit ledger).
- **Real-Time Cross-Device Sync**: Lightweight revision polling (`/api/store-rev/<storeId>`) keeps Products, Sales, and Khata synced across open devices with a live status indicator.
- **WhatsApp Bill & Khata Sharing**: Auto-fills existing customer WhatsApp numbers at checkout (or lets you add new customers inline) and shares formatted bills or date-wise Khata statements directly via WhatsApp.
- **Bill Receipt & Print**: Instant printable/shareable bill receipt after every checkout.
- **20 Built-in Themes**: Includes **Nordic** (default), **Emerald Sage**, and 18 other curated light/dark themes with instant theme-matched splash loading.
- **Persistent 30-Day Auth Session**: Refreshing the browser keeps your store logged in without losing state.
- **Help & Support**: Built-in support ticket form on the login screen that sends messages directly to the Super Admin Dashboard.

### 🛡️ Super Admin Web Panel (Separate Web Portal)
- **Full-Width SaaS Dashboard**: Monitor Monthly Recurring Revenue (MRR), active stores, expiring plans, and live customer support messages.
- **Revenue Overview**: Interactive Monthly / Yearly revenue trend chart.
- **Store Management**: Create new store accounts, inspect each store's product catalog, extend subscription plans, or suspend/delete stores.
- **Live Support Chat**: Receive and reply to store support tickets with unread badges and resolution tracking.
- **20 Themes**: Shares the same 20-theme system as the Store App.

---

## 🏗️ Architecture

```text
Kiran POS APP/
├── lib/
│   ├── main.dart                  # Store POS App entry point
│   ├── main_admin.dart            # Super Admin Web Portal entry point
│   ├── app/                       # App & Admin root widgets
│   ├── core/
│   │   ├── models/                # Data models (Product, Sale, KhataAccount, SupportTicket)
│   │   ├── services/              # Local storage, SaaS sync, barcode lookup, auth session
│   │   ├── state/                 # PosController (state + real-time sync)
│   │   ├── theme/                 # 20-theme system (Nordic default)
│   │   └── widgets/               # Dynamic UPI QR card, SmartBarcodeView, ProductImage
│   └── features/                  # Home, Billing, Products, Khata, Profile, Admin, Auth
├── web/                           # PWA assets, index.html, barcode_engine.js, OG preview
├── saas_server.py                 # Lightweight Python HTTP/API server (gzip + ETag 304)
├── data/                          # JSON persistence store + automatic .bak backups
└── marketing/                     # Walkthrough & promo Reels videos + captions
```

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`3.27.4` or newer)
- Python `3.10+`

### 1. Clone the repository
```bash
git clone https://github.com/MuhamadHanjla01/kirans-pos.git
cd kirans-pos
flutter pub get
```

### 2. Build the Web Apps (Store POS + Super Admin)
```bash
# Build Store POS App
flutter build web --release --pwa-strategy=none

# Build Super Admin Portal
flutter build web -t lib/main_admin.dart -o build/admin --release --pwa-strategy=none
```

### 3. Run the SaaS Server
```bash
python3 saas_server.py
```

Once running, open:
- **Store POS App:** `http://localhost:8090/`
- **Super Admin Panel:** `http://localhost:8095/`
- **API Health Check:** `http://localhost:8091/api/health`

### 4. Run Tests
```bash
flutter analyze
flutter test
```

---

## 📱 How to Use

1. **Login to Store App (`:8090`)**: Sign in with your store credentials (created from the Super Admin Panel).
2. **Set Your UPI ID**: Go to **Profile** → edit your **UPI ID** so dynamic QR codes use your account.
3. **Add Products**: Open **Products** → tap **+** → scan a barcode (auto-fetches product info) or capture/upload an image and set the price.
4. **Create a Bill**: Tap **+** on the bottom bar → scan multiple items → choose **Cash**, **UPI** (shows live scannable QR), or **Khata** (supports split payment + auto-filled WhatsApp sharing).
5. **Manage Khata**: Open **Khata** to view customer balances, date-wise purchase history, edit/remove customers, or send statements on WhatsApp.
6. **Super Admin (`:8095`)**: Manage all stores, extend plans, view store products, and reply to support tickets in real time.

---

## 🎥 Demo & Walkthrough
Check the [`marketing/`](marketing/) folder for the full step-by-step walkthrough video (`kirans_pos_full_walkthrough.mp4`) and Instagram captions.

---

## 👥 Contributors
- **[MuhamadHanjla01](https://github.com/MuhamadHanjla01)** — Creator & Maintainer
- **[AliHassanOffical](https://github.com/AliHassanOffical)** — Contributor

---

## 📄 License
This project is open-source under the MIT License.
