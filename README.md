# Diamond Stock & Inventory Management System

A robust, enterprise-grade **Diamond Stock & Inventory Management System** built for high-precision diamond trading, manufacturing, and wholesale businesses. The application provides real-time stock tracking, weight management in Karats & Cents, sales/rejection logs, automated financial valuations, activity auditing, and multi-format report exports (PDF & Excel).

Designed with a responsive Flutter frontend and a lightweight FastAPI backend, the system seamlessly runs on **Android Mobile, Android Tablets, Windows Desktop, and Web**.

---

## 🌟 Key Features

### 💎 Precision Stock Management
- **Multi-Category Tracking**: Categorize diamond inventory into distinct groups (e.g., *New*, *Old*, *Extra*) and custom diamond classifications.
- **Karat & Cent Weight Calculations**: High-precision dual-unit weight tracking (**1 Karat = 100 Cents**) ensuring exact inventory control down to hundredths of a karat.
- **Dynamic Price & Valuation**: Automatic real-time total stock valuation based on current price-per-karat rates.
- **Batch Entry System**: Rapid bulk inventory entry with auto-prefilling for existing stock records.

### 🔄 Rejections & Sales Outflow
- **Sales & Rejection Logging**: Record partial or full sales/rejections with buyer details, sold price, and custom remarks.
- **Automatic Inventory Reconciliation**: Real-time deduction of sold karat/cent weights with remaining stock calculation.

### 📜 Comprehensive Activity Logs & Audit Trail
- **Complete Accountability**: Track every single addition (`+`), removal (`-`), price update, and stock modification.
- **User Traceability**: Identifies the exact user who executed each inventory change.
- **Timezone Standardization**: All system timestamps operate under **Delhi / Indian Standard Time (IST, UTC+05:30)**.

### 📊 Financial Dashboard & Analytics
- **Live Business Metrics**: Real-time overview of total inventory worth, total karat weight, daily inflows, and outflows.
- **Date-Filtered Analysis**: Inspect historical inventory state and movements by selecting any previous date.

### 📑 Professional Report Generation & Export
- **PDF & Excel (.xlsx) Exports**: Generate printable PDF summaries or Excel datasheets for internal auditing or client distribution.
- **Filtered Exports**: Export filtered reports by stock category, type, or item status with automated summary statistics.

### 📱 Fully Responsive Cross-Platform UI
- Seamlessly adapts across **Android Phones**, **Android Tablets**, **Windows Desktop**, and **Web browsers**.
- Smooth horizontal and vertical table scrolling, optimized for both touch devices and mouse workflows.

---

## 🔒 Security Features

- **JWT Authentication**: Secure JSON Web Token (JWT) user authentication with token expiration handling.
- **Role-Based Access Control (RBAC)**: Distinct permissions for `ADMIN` and `USER` roles to prevent unauthorized modifications.
- **Encrypted Local Storage**: Sensitive session data stored via platform-level secure storage (`FlutterSecureStorage`).
- **Passcode / PIN Verification**: Security verification for critical stock edits and rejections.
- **Session Auto-Expiry**: Automatic user logout after inactivity periods to safeguard terminal access.

---

## 🛠️ Tech Stack

### **Frontend**
- **Framework**: [Flutter](https://flutter.dev/) (Cross-Platform Mobile, Desktop, Web)
- **State Management**: [Riverpod](https://riverpod.dev/)
- **HTTP Client**: `http` with interceptors for JWT authorization headers
- **Secure Storage**: `flutter_secure_storage`
- **Exports**: `excel` (Excel datasheet generation) & `pdf` / `printing` (PDF creation)
- **Time Utilities**: `intl` with custom IST timezone formatter

### **Backend**
- **Framework**: [FastAPI](https://fastapi.tiangolo.com/) (Python 3.9+)
- **Server**: [Uvicorn](https://www.uvicorn.org/) ASGI Server
- **ORM & Database Toolkit**: [SQLAlchemy](https://www.sqlalchemy.org/)
- **Data Validation**: [Pydantic](https://docs.pydantic.dev/) v2
- **Authentication**: `python-jose` (JWT) & `passlib` / `bcrypt`

### **Database & Cloud Services**
- **Database Engine**: [PostgreSQL](https://www.postgresql.org/) (Hosted on **[Supabase](https://supabase.com/)**)
- **Authentication Service**: Supabase Auth (User management & JWT tokens)
- **Timezone Handling**: UTC / IST offset standardization (`+05:30`)

---

## 📁 Project Structure

```
SP_DDC_CDSTAR/
├── backend/                  # FastAPI Python Backend
│   ├── app/
│   │   ├── main.py           # FastAPI entry point & CORS setup
│   │   ├── models.py         # SQLAlchemy database models
│   │   ├── schemas.py        # Pydantic schemas
│   │   ├── tz_utils.py       # IST Timezone utilities
│   │   ├── dependencies.py   # Auth & DB session dependencies
│   │   └── routers/          # API Route Controllers
│   │       ├── auth.py       # Login, User Registration & Roles
│   │       ├── stock.py      # Stock CRUD & Karat Movements
│   │       ├── rejection.py  # Rejections & Sales Outflow
│   │       ├── dashboard.py  # Live Analytics Metrics
│   │       └── reports.py    # Report Data Aggregations
│   ├── requirements.txt      # Python dependencies
│   └── venv/                 # Python Virtual Environment
│
└── frontend/                 # Flutter Application
    ├── lib/
    │   ├── main.dart         # Flutter entry point
    │   ├── models/           # Dart data models
    │   ├── providers/        # Riverpod state providers
    │   ├── services/         # API & Auth services
    │   ├── utils/            # Responsive breakpoints & IST date formatting
    │   └── screens/          # Application UI Screens
    │       ├── login_screen.dart
    │       ├── home_screen.dart
    │       ├── stock_screen.dart
    │       ├── stock_detail_screen.dart
    │       ├── rejections_screen.dart
    │       ├── logs_screen.dart
    │       └── reports_screen.dart
    └── pubspec.yaml          # Flutter dependencies
```

## 🛡️ License

Private & Proprietary. All rights reserved by **SP Impex | CD Star | DDC Diamonds**.
