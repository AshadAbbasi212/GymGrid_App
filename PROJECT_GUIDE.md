# GymGrid — Program Features & Functionalities Guide

**GymGrid** is a multi-tenant **Gym & Fitness Studio Management Platform** that enables multiple independent gyms and fitness clubs to run their complete operations under one platform while keeping each facility's data strictly isolated (`gym_id`).

---

## 1. Core Platform Features

- **Multi-Gym Tenant Isolation**: Every gym operates within its own isolated workspace (`gym_id`). Gym Administrators can only view and manage their assigned facility's members, membership plans, lockers, attendance, payments, reminders, reports, and audit logs.
- **Role-Based Workspaces**: Dedicated portals and permissions across **Super Admin** (`/admin`), **Gym Admin** (`/gym`), **Member** (`/member`, `/onboarding`), and **Public Visitors** (`/`, `/gyms`, `/about`, `/request-gym`).
- **Multi-Currency Support**: Each gym configures its own billing currency (`USD`, `PKR`, `EUR`, `GBP`, `AED`, `CAD`, `AUD`, `INR`), reflected across public gym listings, dashboards, plans, analytics, reminders, and downloadable PDF receipts.
- **QR Code Digital Passes & Front-Desk Scanning**: Every member receives a scannable QR digital membership pass on `/member` (`GYMGRID:MEMBER:<member_id>:<gym_id>`), and reception staff can check members in by searching or scanning/entering their pass code.
- **Dual In-App Reminders (Member & Admin)**: Automated daily sweeps, manual reminder sweeps, and check-in triggers notify **both** the member and the gym administrator via a live header notification bell (with independent read/unread tracking) and an urgent alert banner in the Member Portal.
- **Front-Desk Reception Check-In Warnings**: Selecting a member or scanning their pass on `/gym/attendance` immediately warns reception staff if the member's plan is expiring within 7 days or if they have an unpaid/overdue fee.
- **Account Security & Protection**: HttpOnly cookie authentication with automatic session refresh, Argon2 password hashing, single-use forgot/reset password links, token-version invalidation on logout/password reset, and rate limiting on public auth and gym application endpoints.
- **Editorial Adaptive Theme**: Supports both Light (`#F6F5F1` stone) and Dark (`#101113` matte charcoal with `#D9F99D` lime-volt highlights) modes across public pages and dashboards.

---

## 2. Authentication, Password Recovery & Settings

- **Member Sign Up (`/register`)**: New users register an account (`username`, `email`, `password`, name, phone, address) and proceed directly to gym onboarding (`/onboarding`).
- **Sign In (`/login`)**: Accepts either **username** or **email** and automatically directs users to their role dashboard (`/admin`, `/gym`, `/member`, or `/onboarding`).
- **Forgot & Reset Password (`/forgot-password`, `/reset-password`)**: Users can request a time-limited, single-use password reset link by email; resetting the password invalidates older sessions automatically.
- **Unified Account Settings (`/settings`)**: Available to Super Admins, Gym Admins, and Members to update personal contact info (`first_name`, `last_name`, `phone`, `address`) or change their password.
- **Sign Out**: Revokes active session tokens and clears authentication cookies.

---

## 3. Public Experience (No Login Required)

| Page | Features |
| :--- | :--- |
| **Landing Page (`/`)** | Platform overview highlighting capabilities for Super Admins, Gym Admins, and Members with quick navigation to register, sign in, browse gyms, or request studio onboarding. |
| **Registered Gyms Directory (`/gyms`)** | Searchable catalog of active participating gyms showing facility address, phone number, active membership tiers, duration terms, and prices formatted in each gym's currency. |
| **About (`/about`)** | Overview of GymGrid's multi-facility design and core modules. |
| **Request Gym Onboarding (`/request-gym`)** | Public application form for gym owners to apply to join GymGrid with their contact details and inquiry message. |

---

## 4. Super Admin Features (`/admin`)

Designed for the platform owner overseeing all registered studios.

- **Platform Overview & Gyms Management (`/admin`)**:
  - Live platform KPIs (total gyms, gym admins, active members, monthly revenue, pending requests).
  - Search, paginate, create, edit (name, address, contact, currency, active status), and delete gyms.
- **Gym Administrators Management (`/admin/gym-admins`)**:
  - Create Gym Admin accounts linked to a specific facility, edit profile details or active status, reassign an admin to another gym, and remove admin accounts.
- **Gym Onboarding Requests & 1-Click Provisioning (`/admin/requests`)**:
  - Filter applications by status (`All`, `Pending`, `Approved`, `Rejected`) and search by applicant or message.
  - **1-Click Approve & Provision**: Atomically approves a studio request, creates the new `Gym` (with chosen currency), and provisions its primary `GymAdmin` login in one step.
  - Supports standalone **Approve** / **Reject** status updates as well.
- **Platform Notification Bell**: View unread renewal/overdue reminder alerts across gyms from the top header.

---

## 5. Gym Admin Features (`/gym`)

Designed for studio owners and front-desk operators, strictly scoped to their assigned gym (`gym_id`).

- **Facility Operations Dashboard (`/gym`)**:
  - Edit facility info (`name`, `address`, `contact_number`, `currency`).
  - Pending Activation alert banner linking straight to self-onboarded members awaiting fee confirmation.
  - Real-time KPIs: Active Members, Revenue This Month, Expiring Within 7 Days, and Unpaid / Overdue count & balance.
  - Locker Inventory utilization bar (`%` occupied vs available).
  - Actionable tables for **Expiring Within 7 Days** and **Recent Payments**.
- **Members Management & Lifecycle (`/gym/members` & `/gym/members/[id]`)**:
  - Search by name, username, email, or phone; filter by status (`All`, `Active`, `Pending Activation`, `Expiring Soon`, `Expired`, `Inactive`) and membership plan; sort and paginate.
  - **Enroll New Member**: Create user login, assign membership plan & dates, set initial payment status/method, and optionally assign an available **locker** in one form.
  - **Member Detail Workspace (`/gym/members/[id]`)**: Edit member profile and term dates, assign or renew plans with automatic payment creation, activate or deactivate access, view member billing history with PDF receipts, and cleanly delete members (automatically releasing assigned lockers and removing user credentials).
- **Daily Attendance & Floor Check-In (`/gym/attendance`)**:
  - **Full-Day Facility Counters**: Live SQL totals for **Visits Today**, **Currently On Floor**, and **Completed Sessions**.
  - **Async Searchable Check-In & Camera/QR Pass Scan**: Search active members on demand (no dropdown limit), scan passes live using a laptop webcam or mobile phone camera (**Scan with Camera**), or use a USB QR scanner / pass link (`?scan=...`) for instant check-in.
  - **Reception Check-In Warnings**: Automatically alerts staff before and during check-in when a member's plan expires within 7 days or has an unpaid/overdue balance, and records an in-app notification for both Member and Admin.
  - **Check-Out & Visit History**: One-click check-out with date, floor status tabs (`All Visits`, `On Floor`, `Checked Out`), and search.
- **Locker Inventory (`/gym/lockers`)**:
  - Grid and table views to add, rename, filter (`All`, `Available`, `Occupied`), search, and delete lockers.
  - Assign lockers to members using an async searchable member picker or release occupied lockers cleanly.
- **Membership Plans (`/gym/plans`)**:
  - Grid and table views showing price, daily cost breakdown, duration, and active/inactive toggle.
  - Create, edit, and delete facility plans (blocking deletion while active members hold the plan).
- **Payments, Overdue Fees & PDF Receipts (`/gym/payments`)**:
  - Filter ledger by status (`paid`, `pending`, `failed`), payment method (`cash`, `bank`, `card`), and keyword search.
  - Record manual payments via searchable member picker; status syncing safely applies to the latest billing cycle without unintended flips from historical edits.
  - Dedicated **Overdue Fees** tab listing past-due/unpaid accounts with days overdue and 1-click **Collect Fee**.
  - Generate formatted **PDF Receipts** (`GG-PAY-{id}`) displaying gym info, currency-formatted amount, method, and status.
- **Reminders & In-App Alerts (`/gym/reminders` & Notification Bell)**:
  - Automated periodic sweeps plus on-demand **Run Reminder Sweep** detect memberships expiring within 7 days (`expiring_soon`) and overdue balances (`overdue_fee`) with 24-hour deduplication.
  - Sends in-app alerts to **both** the Gym Admin's header bell (linking to the member's profile) and the Member's portal/bell, with filterable logs on `/gym/reminders`.
- **Analytics & CSV Exports (`/gym/reports`)**:
  - Interactive monthly bar chart comparing paid revenue vs pending dues across 3, 6, or 12 months.
  - Membership plan adoption table showing active member share per tier.
  - One-click **Export Revenue CSV** and **Export Members CSV** downloads.
- **Audit Logs (`/gym/audit-logs`)**:
  - Immutable activity trail recording creations, updates, deletions, plan assignments, locker changes, payments, and check-ins/check-outs with actor, entity, summary, and timestamp.

---

## 6. Member Portal Features (`/onboarding`, `/member`, `/member/change-plan`)

Designed for gym members managing their own membership.

- **Self-Service Gym Onboarding (`/onboarding`)**:
  - Newly registered members browse active participating gyms, compare plans and pricing, select a payment method, enter contact details, and complete registration.
- **Member Dashboard (`/member`)**:
  - **Live Reminder Banner & Header Bell**: Displays active alerts when membership is pending activation, expiring within 7 days, or overdue, with unread notification dismissal and quick renewal link.
  - **Digital Membership Pass & QR Code**: Live pass showing gym name, active plan, status badge (`Active`, `Expired`, `Pending Activation`), term progress bar, days remaining, and a scannable QR code (`GYMGRID:MEMBER:<id>:<gym_id>`) compatible with mobile cameras, laptop webcams, and front-desk scanners.
  - **Contact Profile, Assigned Locker, Payment History & Recent Visits**: Quick phone/address updates, locker display, personal billing ledger with PDF receipt downloads, and recent floor check-in/check-out records.
- **Update / Renew / Transfer Plan (`/member/change-plan`)**:
  - Renew or switch plans within the current gym (keeping unexpired active access intact) or transfer to another participating GymGrid facility (automatically releasing any previous locker).
