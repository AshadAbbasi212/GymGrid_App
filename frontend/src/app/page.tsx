import { ArrowRight, Building2, CheckCircle2, FileText, Lock, ShieldCheck } from "lucide-react";
import Link from "next/link";
import { Footer } from "@/components/footer";
import { Navbar } from "@/components/navbar";
import { Badge } from "@/components/ui/badge";
import { buttonVariants } from "@/components/ui/button";
import { cn } from "@/lib/utils";

const PILLARS = [
  {
    index: "01 / ISOLATION",
    title: "Per-Gym Data Boundaries",
    description:
      "Every gym administrator is scoped server-side to their assigned club across members, plans, lockers, and financial ledgers.",
  },
  {
    index: "02 / BILLING",
    title: "Automated Due Tracking",
    description:
      "Instant PDF receipts per transaction, automatic overdue calculation, and scheduled 7-day renewal reminder sweeps.",
  },
  {
    index: "03 / FLOOR OPS",
    title: "Check-Ins & Locker Matrix",
    description:
      "Real-time front-desk check-in log paired with one-click locker inventory assignment and CSV reporting.",
  },
];

const CAPABILITIES = [
  {
    title: "Member Lifecycle & Plans",
    description:
      "Enroll members, set custom start and expiry terms, track expiring accounts, and support seamless plan switches.",
  },
  {
    title: "Billing & PDF Receipts",
    description:
      "Record cash, bank, or card fees, keep membership activation synced with payments, and export branded PDF receipts.",
  },
  {
    title: "Locker Matrix",
    description:
      "Monitor occupied vs. available units visually, enforce one-locker-per-member rules, and auto-release on club transfer.",
  },
  {
    title: "Daily Floor Attendance",
    description:
      "Fast front-desk check-in/check-out log that validates active plans and records full visit timestamps.",
  },
  {
    title: "Renewal & Due Reminders",
    description:
      "Run scheduled or on-demand sweeps flagging plans expiring within 7 days and overdue accounts cleanly.",
  },
  {
    title: "Reports, CSV & Audit Trail",
    description:
      "Review monthly revenue charts, download revenue and member CSVs, and inspect immutable change logs.",
  },
];

const PORTALS = [
  {
    role: "Super Admin",
    summary: "Multi-club governance",
    points: [
      "Provision new gym locations",
      "Assign scoped facility administrators",
      "Review and approve gym onboarding requests",
    ],
  },
  {
    role: "Gym Admin",
    summary: "Isolated club operations",
    points: [
      "Strict single-gym tenant data isolation",
      "Full member, plan, locker & billing ledger",
      "Attendance desk, PDF receipts & CSV exports",
    ],
  },
  {
    role: "Trainer Portal",
    summary: "Coaching & session desk",
    points: [
      "Manage weekly availability & booking slots",
      "Confirm or complete member training sessions",
      "Track assigned athletes' BMI & workout logs",
    ],
  },
  {
    role: "Member Portal",
    summary: "Digital membership pass",
    points: [
      "Live membership card & term countdown",
      "AI coach, workout log & trainer bookings",
      "Switch locations, buy supplements & receipts",
    ],
  },
];

export default function HomePage() {
  return (
    <div className="flex min-h-screen flex-col">
      <Navbar />

      <main className="flex-1">
        {/* Editorial Hero */}
        <section className="border-b border-border">
          <div className="mx-auto grid max-w-6xl grid-cols-1 items-center gap-12 px-4 py-16 sm:px-6 lg:grid-cols-12 lg:px-8 lg:py-24">
            <div className="space-y-6 lg:col-span-7">
              <div className="inline-flex items-center gap-2 rounded-full border border-border bg-card px-3.5 py-1 text-xs font-medium text-muted-foreground">
                <span className="h-1.5 w-1.5 rounded-full bg-pulse" />
                Multi-Tenant Athletic Club Operating System
              </div>

              <h1 className="font-display text-4xl font-bold tracking-[-0.03em] sm:text-5xl lg:text-[3.5rem] leading-[1.05]">
                Run your club with quiet precision.
              </h1>

              <p className="max-w-xl text-base sm:text-lg text-muted-foreground leading-relaxed">
                Memberships, locker inventory, daily floor check-ins, PDF receipts, and overdue
                tracking—strictly isolated per location and built for both front desks and members.
              </p>

              <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-3 pt-1">
                <Link
                  href="/register"
                  className={cn(buttonVariants({ size: "lg" }), "rounded-full px-7")}
                >
                  Register as Member
                  <ArrowRight className="h-4 w-4" />
                </Link>
                <Link
                  href="/gyms"
                  className={cn(
                    buttonVariants({ size: "lg", variant: "outline" }),
                    "rounded-full px-7"
                  )}
                >
                  <Building2 className="h-4 w-4" />
                  Browse Locations
                </Link>
              </div>

              <div className="flex flex-wrap items-center gap-x-6 gap-y-2 pt-3 text-xs text-muted-foreground">
                <span className="inline-flex items-center gap-1.5">
                  <Lock className="h-3.5 w-3.5" />
                  Argon2 + httpOnly Cookie Auth
                </span>
                <span className="inline-flex items-center gap-1.5">
                  <ShieldCheck className="h-3.5 w-3.5" />
                  Strict Multi-Gym Isolation
                </span>
                <span className="inline-flex items-center gap-1.5">
                  <FileText className="h-3.5 w-3.5" />
                  PDF Receipts &amp; CSV Exports
                </span>
              </div>
            </div>

            {/* Minimal Studio Snapshot Card */}
            <div className="lg:col-span-5">
              <div className="rounded-2xl border border-border bg-card p-6 space-y-5">
                <div className="flex items-center justify-between border-b border-border pb-4">
                  <div>
                    <p className="font-mono text-[10px] uppercase tracking-widest text-muted-foreground">
                      Studio 01 · Live Telemetry
                    </p>
                    <p className="font-display font-semibold text-base mt-0.5">
                      Iron Peak Fitness
                    </p>
                  </div>
                  <Badge variant="success" dot>
                    Operational
                  </Badge>
                </div>

                <div className="grid grid-cols-2 divide-x divide-border rounded-xl border border-border bg-background/60">
                  <div className="p-4">
                    <p className="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">
                      Active Members
                    </p>
                    <p className="mt-1.5 font-display text-2xl font-bold tabular-nums">148</p>
                    <p className="text-[11px] text-emerald-700 dark:text-[#d9f99d] mt-0.5">
                      94% retention
                    </p>
                  </div>
                  <div className="p-4">
                    <p className="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">
                      Monthly Revenue
                    </p>
                    <p className="mt-1.5 font-display text-2xl font-bold tabular-nums">$12,480</p>
                    <p className="text-[11px] text-muted-foreground mt-0.5">PDF receipts ready</p>
                  </div>
                </div>

                <div className="space-y-2">
                  <div className="flex items-center justify-between text-xs">
                    <span className="font-medium">6-Month Collections</span>
                    <span className="font-mono text-[11px] text-muted-foreground">USD</span>
                  </div>
                  <div className="flex items-end gap-2 h-20 pt-1">
                    {[38, 52, 46, 70, 82, 96].map((pct, idx) => (
                      <div key={idx} className="flex-1 flex flex-col justify-end h-full">
                        <div
                          className={cn(
                            "w-full rounded-sm transition-all",
                            idx === 5
                              ? "bg-foreground dark:bg-[#d9f99d]"
                              : "bg-muted border border-border"
                          )}
                          style={{ height: `${pct}%` }}
                        />
                      </div>
                    ))}
                  </div>
                </div>

                <div className="flex items-center justify-between border-t border-border pt-3.5 text-xs text-muted-foreground">
                  <span>Floor check-ins today: <strong className="text-foreground tabular-nums">34</strong></span>
                  <span className="inline-flex items-center gap-1.5">
                    <span className="h-1.5 w-1.5 rounded-full bg-pulse" />
                    18 / 24 Lockers Free
                  </span>
                </div>
              </div>
            </div>
          </div>

          {/* Architectural 3-Column Strip */}
          <div className="mx-auto max-w-6xl px-4 pb-16 sm:px-6 lg:px-8">
            <div className="grid grid-cols-1 divide-y divide-border rounded-2xl border border-border bg-card sm:grid-cols-3 sm:divide-y-0 sm:divide-x">
              {PILLARS.map((p) => (
                <div key={p.index} className="p-6 space-y-2">
                  <p className="font-mono text-[10px] uppercase tracking-widest text-muted-foreground">
                    {p.index}
                  </p>
                  <h2 className="font-display text-base font-semibold">{p.title}</h2>
                  <p className="text-xs leading-relaxed text-muted-foreground">{p.description}</p>
                </div>
              ))}
            </div>
          </div>
        </section>

        {/* Capabilities Grid */}
        <section className="mx-auto max-w-6xl px-4 py-20 sm:px-6 lg:px-8">
          <div className="max-w-2xl mb-12 space-y-2">
            <p className="font-mono text-[11px] uppercase tracking-widest text-muted-foreground">
              Built for Real Gym Operations
            </p>
            <h2 className="font-display text-3xl font-bold tracking-tight">
              Everything your front desk and members rely on
            </h2>
          </div>

          <div className="grid grid-cols-1 gap-px overflow-hidden rounded-2xl border border-border bg-border md:grid-cols-2 lg:grid-cols-3">
            {CAPABILITIES.map((item, idx) => (
              <div key={item.title} className="bg-card p-6 sm:p-7 space-y-2.5">
                <p className="font-mono text-[11px] text-muted-foreground">
                  {String(idx + 1).padStart(2, "0")}
                </p>
                <h3 className="font-display text-base font-semibold">{item.title}</h3>
                <p className="text-sm text-muted-foreground leading-relaxed">{item.description}</p>
              </div>
            ))}
          </div>
        </section>

        {/* Role Portals */}
        <section className="border-y border-border bg-card/50 py-20">
          <div className="mx-auto max-w-6xl px-4 sm:px-6 lg:px-8">
            <div className="mb-12 space-y-2">
              <p className="font-mono text-[11px] uppercase tracking-widest text-muted-foreground">
                Four Tailored Workspaces
              </p>
              <h2 className="font-display text-3xl font-bold tracking-tight">
                Role-aware portals out of the box
              </h2>
            </div>

            <div className="grid grid-cols-1 gap-6 md:grid-cols-2 lg:grid-cols-4">
              {PORTALS.map((portal) => (
                <div
                  key={portal.role}
                  className="flex flex-col rounded-2xl border border-border bg-card p-6 space-y-5"
                >
                  <div className="space-y-2">
                    <Badge variant="default" dot className="w-fit">
                      {portal.role}
                    </Badge>
                    <h3 className="font-display text-lg font-semibold">{portal.summary}</h3>
                  </div>
                  <div className="flex-1 space-y-2.5 text-sm text-muted-foreground">
                    {portal.points.map((pt) => (
                      <div key={pt} className="flex items-start gap-2.5">
                        <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-emerald-700 dark:text-[#d9f99d]" />
                        <span>{pt}</span>
                      </div>
                    ))}
                  </div>
                </div>
              ))}
            </div>
          </div>
        </section>

        {/* Matte Charcoal Studio CTA */}
        <section className="mx-auto max-w-6xl px-4 py-16 sm:px-6 lg:px-8">
          <div className="rounded-3xl border border-border bg-[#101113] p-8 sm:p-12 text-[#f5f5f2]">
            <div className="flex flex-col items-start justify-between gap-6 md:flex-row md:items-center">
              <div className="space-y-2 max-w-xl">
                <p className="font-mono text-[11px] uppercase tracking-widest text-[#d9f99d]">
                  Club Onboarding
                </p>
                <h2 className="font-display text-2xl sm:text-3xl font-bold tracking-tight">
                  Ready to launch your fitness studio on GymGrid?
                </h2>
                <p className="text-sm text-[#9c9b94]">
                  Submit a registration inquiry and start managing memberships, lockers, attendance,
                  and automated billing cleanly.
                </p>
              </div>
              <Link
                href="/request-gym"
                className="inline-flex h-11 items-center justify-center gap-2 rounded-full bg-[#d9f99d] px-6 text-sm font-semibold text-[#101113] transition-opacity hover:opacity-90 shrink-0"
              >
                Request Gym Onboarding
                <ArrowRight className="h-4 w-4" />
              </Link>
            </div>
          </div>
        </section>
      </main>

      <Footer />
    </div>
  );
}
