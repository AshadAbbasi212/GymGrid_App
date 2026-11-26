# GymGrid — Program Features & Functionalities Guide

**GymGrid** is a multi-tenant **Gym & Fitness Studio Management Platform** that lets multiple independent fitness facilities operate under a single application while keeping each gym's data completely isolated (`gym_id`). It provides dedicated portals and workflows for **Platform Super Admins**, **Gym Administrators**, **Studio Members**, and **Public Visitors**.

---

## 1. Core Capabilities at a Glance

- **Multi-Gym Tenant Isolation**: Every gym operates inside its own isolated scope (`gym_id`). Gym Admins can only view and manage their own facility's members, plans, lockers, attendance, payments, reminders, reports, and audit logs.
- **Role-Based Access Control**: Strict enforcement across both frontend navigation (`proxy.ts`) and backend API permissions for three roles: `super_admin`, `gym_admin`, and `member`.
- **Self-Service Onboarding & Registration**: Prospective studio owners can apply through a public onboarding request form, and new athletes/members can register an account, browse gyms, pick a membership plan, and activate their membership online.
- **Complete Membership Lifecycle**: Enrollment, plan assignment, duration tracking (`start_date` / `end_date`), expiration countdown, activation/deactivation, plan switching, renewals, and cross-gym transfers.
- **Billing, Overdue Tracking & PDF Receipts**: Manual and enrollment-linked fee recording (`cash`, `bank`, `card`), payment statuses (`paid`, `pending`, `failed`), overdue balance tracking, and downloadable PDF receipts (`GG-PAY-*`).
- **Front-Desk Attendance & Floor Occupancy**: Real-time member check-in and check-out tracking, live "currently checked in" status, and per-member visit history.
- **Locker Inventory Management**: Unique locker numbering per gym, live occupancy tracking, and instant assignment or release tied to active members.
- **Automated Reminders & Email Logging**: Scheduled background checks (plus manual triggers) that notify members with upcoming expirations or overdue fees and keep a searchable reminder history log.
- **Analytics, CSV Exports & Audit Trail**: Monthly revenue and plan uptake breakdowns, downloadable revenue/member CSV reports, and immutable audit logs tracking administrative actions.
- **Adaptive Editorial UI**: Light (`#F6F5F1`) and Dark (`#101113` with `#D9F99D` accents) theme support across marketing pages and role workspaces.

---

## 2. Authentication, Sessions & Account Settings

### What the Program Does
- **Sign Up (`/register`)**: New users can register a `member` account with username, email, password (minimum 8 characters), first name, last name, phone, and address. Upon registration, the user receives an active session and is routed to `/onboarding`.
- **Sign In (`/login`)**: Users can log in using either their **username** or **email address** plus password. Once authenticated, GymGrid automatically routes them based on their role:
  - `super_admin` -> `/admin`
  - `gym_admin` -> `/gym`
  - `member` -> `/member` (or `/onboarding` if they have not enrolled in a gym yet)
- **Automatic Session Refresh & Protection**: Sessions use short-lived access tokens and refresh tokens stored securely in HttpOnly cookies (`gymgrid_access_token`, `gymgrid_refresh_token`, `gymgrid_role`). When an access token expires during use, the session refreshes seamlessly in the background.
- **Sign Out**: Clears session cookies across the client and invalidates the active session.
- **Personal Account Settings (`/settings`)**: Available to all authenticated roles (`super_admin`, `gym_admin`, `member`):
  - Update profile information (first name, last name, phone, address).
  - Change account password (validates current password and increments `token_version` to revoke older refresh tokens).

---

## 3. Public Experience (No Login Required)

| Page | Functionality |
| :--- | :--- |
| **Landing Page (`/`)** | Presents the GymGrid platform overview, highlights role capabilities for Platform Admins, Gym Admins, and Members, and provides direct entry points to sign in, register, explore gyms, or apply to onboard a studio. |
| **Registered Gyms Directory (`/gyms`)** | Lists all active participating gyms (`is_active = true`) along with each gym's address, contact number, and active membership plans (name, price, duration in days, and description). |
| **About (`/about`)** | Explains the platform's purpose, multi-facility design, and core modules for facility operators and members. |
| **Request Gym Onboarding (`/request-gym`)** | Public inquiry form where gym owners submit their studio name, email, phone, and onboarding message (`GymRequest` stored as `pending`) for Super Admin review. |

---

## 4. Platform Super Admin Functionalities (`/admin`)

Designed for the platform owner managing the entire network of fitness studios.

### A. Platform Dashboard & Gyms Management (`/admin`)
- **Platform KPIs**: Displays platform-wide totals for registered gyms, active gyms, total members, gym admins, and pending onboarding requests.
- **Create Gym**: Provision a new fitness facility with name, address, contact number, and active/inactive toggle.
- **Edit & Toggle Gyms**: Update any gym's details or activate/deactivate its status.
- **Delete Gym**: Remove a gym and its scoped tenant records.
- **Search & Pagination**: Search gyms by keyword and paginate through registered locations.

### B. Gym Administrators Management (`/admin/gym-admins`)
- **Provision Gym Admins**: Create a `gym_admin` user account and link it directly to one specific gym (`GymAdmin`).
- **Update & Reassign**: Edit administrator details or reassign an administrator to a different gym.
- **Remove Admin**: Delete a gym administrator assignment/account.

### C. Gym Onboarding Requests (`/admin/requests`)
- **Review Studio Applications**: Filter and inspect all incoming requests submitted via `/request-gym` by status (`pending`, `approved`, `rejected`).
- **Approve / Reject Workflow**: Update request statuses as studios are reviewed and onboarded.

---

## 5. Gym Admin Functionalities (`/gym`)

Designed for studio owners and front-desk staff. Every action below operates strictly within the logged-in admin's assigned gym (`gym_id`).

### A. Studio Operations Dashboard (`/gym`)
- **Real-Time Studio Metrics**:
  - **Active Members**: Total active and total enrolled members in the gym.
  - **Revenue This Month**: Total paid membership collections for the current month alongside active membership tiers.
  - **Expiring Within 7 Days**: Count of members nearing plan expiration plus currently expired count.
  - **Unpaid / Overdue**: Count and dollar total of pending/overdue balances.
- **Locker Inventory Bar**: Live percentage and occupied/available locker summary with direct link to locker management.
- **Actionable Feeds**: Lists of **Members Expiring Within 7 Days** and **Recent Payments**, plus quick navigation links.

### B. Member Enrollment & Management (`/gym/members` & `/gym/members/[id]`)
- **Search & Status Filtering**: Search members by name, username, or email and filter by `active`, `expired`, `expiring_soon`, or `inactive`.
- **Enroll New Member**: One-step onboarding modal creating the user login, member profile, selected membership plan (`start_date` and calculated `end_date`), initial payment entry (method & status), and optional locker assignment.
- **Member Detail Workspace (`/gym/members/[id]`)**:
  - Edit member personal information and membership dates.
  - **Assign or Renew Plan**: Assign a new plan or renew an existing one, recalculating `start_date`/`end_date` and automatically recording the corresponding payment.
  - **Activate / Deactivate Access**: Immediately enable or suspend a member's access (`is_active`).
  - **Member Payment Ledger**: View every transaction associated with that specific member and download individual receipts.
  - **Delete Member**: Permanently remove a member record (releasing any assigned locker).

### C. Attendance & Floor Check-In (`/gym/attendance`)
- **Floor Occupancy Tracking**: Shows how many members are currently checked in on the gym floor.
- **Check-In**: Select an active member (with optional visit notes) and log their arrival timestamp (`check_in_at`). Prevents duplicate active check-ins when already on the floor.
- **Check-Out**: Sign out an active visit (`check_out_at`) either by member or by specific attendance record.
- **Attendance History**: Paginated log showing member, date, check-in time, check-out time, status badge, and notes.

### D. Locker Inventory (`/gym/lockers`)
- **Manage Lockers**: Create lockers with unique per-gym locker numbers (e.g., `IP-01`), rename/edit them, or remove unused lockers.
- **Occupancy Status**: Clearly displays `Available` vs `Occupied` lockers along with the assigned member's name.
- **Assign & Unassign**: Assign any available locker to a member in the same gym (automatically blocking double-assignment) or release an occupied locker back into available inventory.

### E. Membership Plans (`/gym/plans`)
- **Tier Configuration**: Create, edit, and delete gym-specific membership plans with:
  - Plan name & description
  - Price (`>= 0`)
  - Duration in days (`> 0`, e.g., 30, 90, 180, 365)
  - Active/Inactive availability flag (controls whether new/onboarding members can select it)

### F. Payments, Overdue Fees & PDF Receipts (`/gym/payments`)
- **Payment Ledger**: Browse and filter all gym transactions by payment status (`paid`, `pending`, `failed`), payment method (`cash`, `bank`, `card`), or member.
- **Record Payment**: Manually log a payment for a member with amount, date, optional due date, method, status, and notes.
- **Overdue Fees View**: Dedicated view listing unpaid/pending invoices (`due_date` / `pending` status) so staff can follow up and update status to `paid` once collected.
- **Downloadable PDF Receipts**: Every payment can be exported as a formatted PDF receipt (`gymgrid-receipt-{id}.pdf`) showing receipt number (`GG-PAY-{id:06d}`), facility details, member details, amount, payment method, status, and date.

### G. Reminders & Automated Scheduling (`/gym/reminders`)
- **Automated Background Runs**: Runs periodically on a configurable interval (`REMINDER_INTERVAL_HOURS`) to detect:
  - Members whose plan is expiring soon (`expiring_soon`)
  - Members with unpaid or overdue balances (`overdue_fee`)
- **Duplicate Prevention & Logging**: Logs each notification (`ReminderLog`) with recipient email, subject, message, type, and timestamp so staff can audit what reminders were sent.
- **Manual Trigger**: Gym Admins can trigger an immediate reminder scan on demand from `/gym/reminders` and filter logs by reminder type.

### H. Reports & CSV Exports (`/gym/reports`)
- **Monthly Revenue Breakdown**: Displays monthly collections over time alongside plan popularity/member distribution across active tiers.
- **CSV Export Downloads**:
  - **Revenue Report (`gymgrid-revenue-report.csv`)**: Exports transaction and revenue records for accounting/spreadsheets.
  - **Members Report (`gymgrid-members-report.csv`)**: Exports the gym's member roster, plans, dates, and status.

### I. Audit Logs (`/gym/audit-logs`)
- **Accountability Trail**: Automatically logs key administrative mutations across members, plans, lockers, payments, and reminders—recording who performed the action (`actor_username`), target entity (`entity_type` & `entity_id`), action type, summary description, structured change payload (`changes_json`), and timestamp.

---

## 6. Member Portal Functionalities (`/onboarding`, `/member`, `/member/change-plan`)

Designed for registered athletes and gym members managing their own fitness membership.

| Page | What Members Can Do |
| :--- | :--- |
| **Gym Onboarding (`/onboarding`)** | First-time setup for newly registered members without an active gym membership. Lets them choose any active gym, review its plans, select a plan and payment method, and enroll immediately. |
| **Member Dashboard (`/member`)** | Displays the member's **Digital Membership Pass** (gym name, current plan, price, `start_date`, `end_date`, days remaining countdown, Active/Expired status), **Assigned Locker** number, **Recent Gym Visits** (check-in/out log), and **Payment History** with one-click **PDF Receipt** downloads. |
| **Update / Change Plan (`/member/change-plan`)** | Lets members renew their current plan, upgrade/downgrade tiers within their gym, or transfer their membership to another participating GymGrid facility, calculating updated start/end dates and recording the new payment. |
| **Account Settings (`/settings`)** | Update personal profile info (name, phone, address) and change account password. |
s