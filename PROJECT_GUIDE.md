# GymGrid — Complete Program Features & Promotional Reference Guide

**GymGrid** is an all-in-one, multi-tenant **Gym & Fitness Studio Management Platform** built to run independent gyms, multi-branch fitness chains, front-desk operations, retail supplement bars, and member self-service portals under one unified system—with strict data isolation (`gym_id`) for every club.

---

## 1. Visual Identity & User Experience Highlights

- **Adaptive Editorial Design (Light & Dark Mode)**: Built-in theme toggle in every header switching seamlessly between a clean **Light Stone (`#F6F5F1`)** daytime aesthetic and a high-contrast **Matte Charcoal (`#101113`) with Electric Lime-Volt (`#D9F99D`)** performance aesthetic.
- **Responsive Across Devices**: Full desktop sidebar navigation and touch-friendly mobile navigation drawer so club owners, front-desk staff, and members can operate smoothly from laptops, tablets, or smartphones.
- **Instant Live Feedback**: Real-time search debouncing, loading skeletons, KPI metric strips, status badges, confirmation dialogs, and toast notifications across every action.

---

## 2. Core Platform Pillars

- **Strict Multi-Gym Tenant Isolation**: Multiple independent fitness clubs operate on the same platform while keeping each club's members, plans, lockers, attendance logs, retail inventory, payments, expenses, reminders, and audit trails strictly separated by `gym_id`.
- **4 Dedicated Experiences**:
  1. **Public Website (`/`, `/gyms`, `/about`, `/request-gym`)** — Club discovery, transparent pricing, and studio onboarding requests.
  2. **Super Admin Control Center (`/admin`)** — Multi-club governance, 1-click studio provisioning, and admin management.
  3. **Gym Admin Operating System (`/gym`)** — Complete day-to-day club operations, QR check-in desk, bulk locker setup, trainer management, retail POS, billing, expenses, and analytics.
  4. **Trainer Coaching Portal (`/trainer`)** — Dedicated coach login to manage weekly availability windows, confirm/complete session bookings, and track assigned athletes' body metrics & workouts.
  5. **Member Portal (`/onboarding`, `/member`)** — Digital QR membership pass, body metrics & AI exercise recommender, daily workout log, trainer booking, supplements/drinks/snacks shop, billing receipts, and plan upgrades/transfers.
- **Full World Currency Support (150+ ISO 4217 Currencies)**: Every gym can be configured in **any world currency** (searchable world currency selector with currency code, full name, and symbol—`USD`, `PKR`, `EUR`, `GBP`, `AED`, `SAR`, `JPY`, `INR`, `CAD`, `AUD`, `CHF`, `BRL`, and 150+ global currencies). Selected currency formats automatically across public listings, membership plans, dashboards, retail products, POS orders, operating expenses, reports, charts, and PDF receipts.
- **QR Digital Pass & Zero-Hardware Check-Ins**: Every member carries a live Digital Pass with a unique scannable QR code (`GYMGRID:MEMBER:<member_id>:<gym_id>`) that works with laptop webcams, mobile rear cameras, native smartphone camera scanners, and USB barcode scanners.
- **Dual-Sided Alerts (Member + Gym Admin)**: Scheduled sweeps and check-in triggers automatically alert **both** the athlete and the gym staff inside the app via the header Notification Bell (with independent read/unread state) and urgent Member Portal banners.
- **Enterprise-Grade Security**: `Argon2` password hashing, `HttpOnly` JWT cookie authentication with silent refresh, `token_version` invalidation on password reset/logout, single-use forgot/reset password links, and sliding-window rate limiting on login, registration, password reset, and public gym applications.

---

## 3. Public Experience (No Login Required)

| Screen | What Users See & Can Do |
| :--- | :--- |
| **Landing Page (`/`)** | Editorial showcase explaining GymGrid's 3-pillar isolation/billing/floor-ops architecture, live studio KPI preview card, capability grid, role portal breakdown, and quick CTAs to register, browse clubs, or apply as a partner gym. |
| **Registered Gyms Directory (`/gyms`)** | Searchable public catalog of active participating gyms displaying studio name, address, phone number, active membership tiers, plan durations, and pricing formatted in each club's local currency. |
| **About Page (`/about`)** | Overview of GymGrid's multi-facility design philosophy and operational modules. |
| **Partner Gym Application (`/request-gym`)** | Public application form where prospective gym owners submit their studio name, email, phone, and onboarding message to join GymGrid. |

---

## 4. Authentication, Onboarding & Account Management

- **Member Sign Up (`/register`)**: New athletes register with username, email, password, full name, phone, and address, then proceed straight into self-service gym selection (`/onboarding`).
- **Unified Sign In (`/login`)**: Accepts either **username** or **email** and automatically routes users directly to their workspace (`/admin`, `/gym`, `/member`, or `/onboarding`).
- **Forgot & Reset Password (`/forgot-password`, `/reset-password`)**: Users request a time-limited, single-use reset link; setting a new password automatically revokes all previous active sessions across devices.
- **Self-Service Gym Onboarding (`/onboarding`)**: New members browse active participating gyms, compare available plans and prices in each club's currency, choose a payment method (`cash`, `bank`, `card`), confirm contact details, and submit their enrollment.
- **Unified Account Settings (`/settings`)**: Shared settings screen for Super Admins, Gym Admins, and Members to edit personal details (`first_name`, `last_name`, `phone`, `address`) or update their password.
- **Clean Sign Out**: Revokes active refresh/access session tokens and clears browser auth cookies.

---

## 5. Super Admin Control Center (`/admin`)

Built for the platform owner overseeing all clubs on the network.

- **Platform Overview & Gyms Management (`/admin`)**:
  - Live KPI strip: **Total Gyms**, **Gym Admins**, **Active Members**, and **Revenue This Month** (plus pending onboarding request badge).
  - Searchable, paginated gyms directory with member count, plan count, locker count, and active/inactive badges.
  - **Add / Edit Gym Dialog**: Configure studio name, address, contact phone, active directory visibility, and **searchable World Currency picker (150+ currencies)**.
  - Delete gyms cleanly when offboarding a studio.
- **Gym Administrators Management (`/admin/gym-admins`)**:
  - View all club administrators alongside their assigned facility.
  - Create new Gym Admin logins assigned to any club, edit profile info or active status, **reassign an admin from one gym to another**, or remove admin accounts.
- **Onboarding Requests & 1-Click Provisioning (`/admin/requests`)**:
  - Filter incoming gym applications by `All`, `Pending`, `Approved`, or `Rejected`, and search by applicant or message.
  - **1-Click Approve & Provision Gym + Admin**: Pre-fills studio & admin fields from the applicant's inquiry, lets the Super Admin pick any world currency and temporary password, and **atomically approves the request, creates the Gym tenant, and provisions its primary Gym Admin login in a single click**.
  - Also supports standalone **Approve** or **Reject** decisions.
- **Platform Header Notification Bell**: Inspect unread renewal and overdue fee alerts from the top bar.

---

## 6. Gym Admin Operating System (`/gym`)

Built for club owners and front-desk staff, strictly scoped to their assigned facility.

### A. Club Operations Dashboard (`/gym`)
- **Facility Header Strip & Edit Info**: Displays operational status (`Operational` / `Paused`), address, phone number, quick links, and an **Edit Info** dialog where the Gym Admin can update club info or change their **operating currency (all world currencies)**.
- **Pending Activation Queue Banner**: Automatically surfaces whenever self-registered members are awaiting front-desk fee confirmation, linking straight to `/gym/members?status=pending_activation`.
- **4-KPI Performance Strip**: Real-time **Active Members**, **Revenue This Month** (combining paid memberships + paid store sales), **Expiring Within 7 Days**, and **Unpaid / Overdue** count & balance.
- **Locker Occupancy Progress Bar**: Live percentage utilization bar (`occupied` vs. `available`) with quick jump to Lockers.
- **Actionable Feeds**: Side-by-side tables for **Expiring Within 7 Days** (highlighting days remaining) and **Recent Payments**.

### B. Members Management & Detail Workspace (`/gym/members` & `/gym/members/[id]`)
- **Search, Filter & Sort Roster**: Filter by status (`All`, `Active`, `Pending Activation`, `Expiring Soon`, `Expired`, `Inactive`) and membership plan; search by name, username, email, or phone; sort and paginate cleanly.
- **Enroll New Member Modal**: Create a member's user login, select their membership plan and start/end dates, set initial payment status (`paid`, `pending`, `failed`) and payment method (`cash`, `bank`, `card`), and **optionally assign both a Locker and a Personal Trainer in the same form**.
- **Member Detail Workspace (`/gym/members/[id]`)**:
  - Edit member profile, dates, and status (`Activate` / `Deactivate` access).
  - Assign or change a member's **Personal Trainer** (`Assigned Personal Trainer` selector) cleanly.
  - Assign or renew membership plans with automatic billing entry creation.
  - View assigned locker, payment history, downloadable PDF receipts, and cleanly delete a member (automatically releasing their locker and removing login credentials so email/username can be re-enrolled if needed).

### B2. Club Trainers & Assignments (`/gym/trainers`)
- Add and manage gym trainers (`gym_id` isolated) with specialty, bio, hourly rate, experience years, and booking status toggles (auto-generating a login for `/trainer`).
- Inspect weekly trainer availability slots, assigned athlete counts, and facility-wide training session bookings with confirm/cancel actions.

### C. Smart Attendance & QR Check-In Terminal (`/gym/attendance`)
- **Full-Day SQL Facility Counters**: Live metrics for **Visits Today**, **Currently On Floor**, and **Completed Sessions**.
- **3-Way Front-Desk Check-In**:
  1. **Live Camera QR Scanner (`Scan with Camera`)**: Built-in webcam and mobile rear-camera decoder powered by `jsQR`—scan a member's QR pass directly in the browser with no extra hardware.
  2. **Native Phone Camera Link (`?scan=...`)**: Smartphone cameras scanning the pass QR format open directly to the check-in terminal with the code ready.
  3. **USB Scanner & Async Member Search**: Accepts keyboard-wedge barcode input (`GYMGRID:MEMBER:<id>:<gym_id>`) or instant searchable `MemberCombobox` lookup that scales smoothly past thousands of members.
- **Live Reception Warnings & Safety Guards**:
  - Selecting a member expiring within 7 days or carrying an unpaid/overdue fee immediately shows an inline **Reception Alert** banner (`Review Account →`) before check-in.
  - Checking in via QR scan triggers a prominent front-desk **Warning Toast** and logs a reminder notification so staff can collect renewals right at reception.
  - Automatically blocks inactive, expired, cross-gym, or duplicate same-day check-ins.
- **Floor Management**: One-click **Check Out**, date picker, search, and floor status tabs (`All Visits`, `On Floor`, `Checked Out`).

### D. Locker Inventory Matrix & Bulk Setup (`/gym/lockers`)
- **Single or Bulk Add Lockers (`Bulk Add Lockers`)**: Create individual lockers or bulk-provision any exact number (`10`, `20`, `33`, `59`, `100`, up to `500`) in one click with custom prefix, starting number, zero-padding, live range preview, and automatic skipping of duplicates.
- Switch seamlessly between visual **Grid View** and structured **Table View**; filter (`All`, `Available`, `Occupied`), search, assign via `MemberCombobox`, and release cleanly.

### E. Membership Plans (`/gym/plans`)
- Visual **Grid View** and **Table View** showing plan price (formatted in gym currency), duration in days, **calculated daily cost breakdown**, and active/inactive visibility badge.
- Create, edit, toggle active status, and delete facility plans (safely blocking deletion while active members are subscribed to a plan).

### F. Payments, Overdue Fees & PDF Receipts (`/gym/payments`)
- **All Payments Ledger**: Filter by status (`paid`, `pending`, `failed`), method (`cash`, `bank`, `card`), and search keyword.
- **Record Payment Modal**: Searchable member picker + **cycle-safe status synchronization** (editing an old historical payment never accidentally flips an active member's current cycle).
- **Dedicated Overdue Fees Tab**: Surfaces unpaid or expired accounts sorted by **Days Overdue**, with due dates, balance due, and **1-Click Collect Fee** pre-filled modal.
- **Branded PDF Receipts (`GG-PAY-{id}`)**: Downloadable ReportLab PDF receipts displaying gym branding, contact info, member info, plan, date, payment method, status, and currency-formatted amount.

### G. Supplements, Drinks & Snacks Store + POS (`/gym/store`)
- **Product Catalog Tab**:
  - Add, edit, toggle visibility, restock, or remove retail items organized across **Supplements** (protein shakes, creatine, pre-workout), **Drinks & Hydration** (electrolytes, energy cans, bottled water), **Snacks & Bars**, **Gear & Accessories**, and **Other**.
  - Live inventory badges (`In Stock`, `Low Stock` when `<= 5`, `Out of Stock` at `0`) with pricing in the gym's currency.
- **Purchases & Orders POS Tab**:
  - **Record Sale (POS)** button lets front-desk staff log counter sales for a specific member (via searchable `MemberCombobox`) or walk-in customers (`Quantity`, live calculated `Total`, `Cash` / `Card` / `Bank`, `Paid` / `Pending` status, notes).
  - Auto-decrements product stock on purchase, supports 1-click **Mark Paid** for pending desk pickups, and **Cancel & Auto-Restock** to restore inventory.
  - Paid retail orders automatically roll into **Club Monthly Revenue** and **Reports**!

### H. Dual In-App Reminders (`/gym/reminders` & Notification Bell)
- Automated background daily sweeps plus an on-demand **Run Reminder Sweep** button and attendance check-in triggers scan for memberships expiring within 7 days (`expiring_soon`) and overdue dues (`overdue_fee`) with 24-hour deduplication.
- Sends notifications **simultaneously** to both the **Gym Admin** (header Notification Bell linking straight to the member's profile) and the **Member** (header Notification Bell + Member Portal urgent alert banner), with independent read/unread tracking.
- Filterable reminder audit table on `/gym/reminders` (`All Types`, `Expiring Soon`, `Overdue Fee`, search).

### I. Unified Analytics, Gym Expenses & CSV Exports (`/gym/reports`)
- **4-KPI Financial Summary**:
  - **Total Revenue**: Combines **Membership Fees + Store Sales** (with both figures broken out cleanly in the subtext).
  - **Gym Expenses**: Total logged operating expenses.
  - **Net Profit**: Live calculation (`Total Revenue − Gym Expenses`) highlighted in green when profitable or rose when in deficit.
  - **Pending & Active**: Open unpaid receivables alongside active/total member count.
- **Interactive Monthly Chart & Breakdown Table**:
  - Hoverable 3-, 6-, or 12-month bar chart comparing **Total Revenue**, **Gym Expenses**, and **Pending Dues** using the gym's configured currency.
  - Monthly table breaking down `Memberships`, `Store Sales`, `Total Revenue`, `Expenses`, `Net Profit`, `Pending`, and `Check-Ins`.
- **Built-In Gym Expenses Ledger (No Separate Spreadsheet Needed)**:
  - Right inside `/gym/reports`, gym admins can **Add Expense**, edit, filter by category (`Rent / Lease`, `Utilities & Power`, `Staff Salaries`, `Equipment`, `Club & Bar Supplies`, `Maintenance & Repairs`, `Marketing`, `Other`), search, paginate, and delete facility expenses.
- **Plan Adoption Breakdown**: Progress bars showing enrolled vs. active members across each membership tier.
- **One-Click CSV Accounting Exports**: Instant downloads for **Revenue CSV** (including Store Sales, Expenses, and Net Profit), **Expenses CSV**, and **Members CSV**.

### J. Immutable Audit Logs (`/gym/audit-logs`)
- Tamper-evident activity log recording creations, updates, deletions, plan assignments, activations/deactivations, locker allocations, payments, expenses, retail store items/orders, and attendance check-ins/check-outs—showing actor, entity badge, summary, expandable structured field diffs, and timestamp.

---

## 6B. Trainer Coaching Portal (`/trainer`)

Built exclusively for club trainers (`trainer` role) scoped to their facility.

- **Trainer KPIs & Notification Bell**: Track assigned athletes, pending booking requests, confirmed sessions, and weekly availability slots—with Notification Bell alerts whenever a member books or cancels.
- **Booking Management**: Confirm, mark Completed, or Cancel member booking requests and send coach replies (`trainer_notes`).
- **Weekly Availability Builder**: Add or remove open training windows across Monday–Sunday and toggle global bookability on/off.
- **Assigned Athlete Progress Viewer**: Inspect any assigned member's weight, height, BMI, fitness goal, workout streak, and recent daily workout logs directly from `/trainer`.

---

## 7. Member Portal Experience (`/member`)

Built for club athletes managing their membership and purchases from phone or desktop.

- **Body Metrics, AI Exercise Coach & Daily Workout Log (`/member/workouts`)**:
  - **Body Profile & BMI**: Save weight (kg), height (cm), age, fitness goal (*Fat Loss*, *Muscle Gain*, *Strength*, *Endurance*, *General Fitness*), experience level, and injury notes to automatically compute BMI and category.
  - **AI Exercise Recommendations**: Personalized daily calorie/protein estimates, balanced **Next Recommended Session** (rotating muscle groups based on yesterday's workout for recovery), and weekly split cards—each featuring **1-Click "Log This Workout"**.
  - **Daily Workout Log & Consistency Streaks**: Quick split buttons (*Leg Day*, *Chest Day*, *Back + Biceps*, *Leg + Arms*, *Cardio*, *Full Body*), exercise/sets logging, duration & calories, consistency streak counter, and muscle-split balance badges.
- **Browse Club Trainers & Book Sessions (`/member/trainers`)**:
  - View the club's coaches, specialties, hourly rates, bio, and open weekly availability slots, plus see your Admin-assigned Primary Coach.
  - Book sessions with automatic double-booking prevention and receive Notification Bell alerts when confirmed or updated.

- **Urgent Alert Banner & Notification Bell (`/member`)**:
  - Automatically alerts members if their account is pending activation, expiring within 7 days, or has an overdue balance—with **Dismiss** and **Renew / Change Plan** buttons, plus a header Notification Bell synced independently from admin read state.
- **Digital Membership Pass & Scannable QR Code (`/member`)**:
  - Signature dark matte card showing club name, active status badge (`Active`, `Pending Activation`, `Expired`), plan name & price in local currency, visual membership term progress bar, days remaining/overdue countdown, and a **live QR Code (`GYMGRID:MEMBER:<id>:<gym_id>`)** ready for front-desk scanning.
- **Supplements, Drinks & Snacks Shop (`/member/shop`)**:
  - Accessible directly from the `/member` header (`Supplements & Snacks`) and sidebar.
  - Browse active club products filtered by **All Items**, **Supplements**, **Drinks**, **Snacks**, and **Gear**, see real-time remaining stock, choose quantity, and check out via **Card (Instant Paid)**, **Cash (Pay at Front Desk)**, or **Bank Transfer**.
  - View personal **My Supplement & Snack Orders** table tracking status (`paid`, `Pay at Desk`, `cancelled`) and totals.
- **Profile, Assigned Locker, Billing Receipts & Floor Visits (`/member`)**:
  - Edit personal phone and address inline, view assigned locker badge, download personal `GG-PAY-*` PDF payment receipts, and inspect recent check-in/check-out gym visits.
- **Update, Renew or Transfer Plan (`/member/change-plan`)**:
  - Upgrade or renew plans within the current club (keeping active unexpired days intact) or transfer seamlessly to any other participating GymGrid club (automatically releasing any previous locker).

---

## 8. Promotional Video Storyboard Guide (For the Video Editor)

Use this sequence to showcase every major capability cleanly in a 60–120 second promo video:

1. **Hook & Brand Reveal (`/`, Dark & Light Theme Toggle)**
   - Show the editorial hero (`"Run your club with quiet precision."`), quick cut toggling between Light Stone and Dark Lime-Volt mode, and the 3-portal positioning (`Super Admin · Gym Admin · Member`).
2. **Fast Multi-Club Expansion (`/gyms` → `/request-gym` → `/admin/requests` → `/admin`)**
   - Flash the public gym catalog (`/gyms`), submit a studio request (`/request-gym`), cut to Super Admin clicking **Provision** for **1-click Gym + Admin setup**, and showcase selecting **any world currency (150+ currencies)** from the searchable Currency Selector.
3. **Member Digital Pass & Zero-Hardware QR Check-In (`/member` → `/gym/attendance`)**
   - Show an athlete opening their dark matte **QR Digital Membership Pass** on `/member`.
   - Cut to the front desk on `/gym/attendance` clicking **Scan with Camera** (plus showing the live **Reception Alert** warning banner for an expiring plan and real-time `Visits Today` / `On Floor` counters updating immediately).
4. **In-Gym Supplements, Drinks & Snacks Shop (`/member/shop` → `/gym/store`)**
   - Show a member browsing protein shakes, hydration drinks, and snacks on `/member/shop` and clicking **Buy Now**—followed by the Gym Admin stock count updating and walk-in POS sale logging on `/gym/store`.
5. **All Revenue, Expenses & True Net Profit in One Report (`/gym/reports`)**
   - Highlight the **Total Revenue** (Memberships + Store Sales), **Gym Expenses**, and **Net Profit** KPIs, hover the interactive monthly Revenue vs. Expenses bar chart, click **Add Expense** right inside Reports (no separate spreadsheet needed), and click **CSV Export**.
6. **Lockers, PDF Receipts & Dual Retention Alerts (`/gym/lockers` → `/gym/payments` → Notification Bell)**
   - Show visual Locker Matrix assignment, 1-click **Overdue Fees** collection with branded `GG-PAY-*` PDF receipt download, and the synchronized **Notification Bell** warning both Member and Gym Admin before a subscription lapses.
7. **Outro Card**
   - End on the GymGrid logo & tagline: **"GymGrid — Quiet precision for every fitness club."**
