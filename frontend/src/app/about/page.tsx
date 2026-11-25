import { CheckCircle2, Cpu, Lock, ShieldCheck, Zap } from "lucide-react";
import Link from "next/link";
import { Footer } from "@/components/footer";
import { Navbar } from "@/components/navbar";
import { Badge } from "@/components/ui/badge";
import { buttonVariants } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";

const PILLARS = [
  {
    title: "Strict Multi-Gym Isolation",
    description:
      "Every gym admin is scoped server-side to their assigned gym across members, plans, lockers, payments, attendance, and audit logs.",
    icon: ShieldCheck,
  },
  {
    title: "Modern Cookie-Backed Security",
    description:
      "Passwords are hashed with Argon2 while JWT access & refresh tokens live inside httpOnly cookies handled by Next.js BFF routes.",
    icon: Lock,
  },
  {
    title: "Real-Time Operational Clarity",
    description:
      "Track expiring plans, overdue fees, floor check-ins, PDF receipts, and downloadable CSV reports without spreadsheet drift.",
    icon: Zap,
  },
  {
    title: "FastAPI + Next.js App Router",
    description:
      "Typed OpenAPI contracts connect SQLAlchemy 2.0 + Alembic migrations to React Query + Zod forms with zero guesswork.",
    icon: Cpu,
  },
];

export default function AboutPage() {
  return (
    <div className="flex min-h-screen flex-col">
      <Navbar />
      <main className="flex-1">
        <section className="border-b border-border/80 bg-muted/25 py-16 sm:py-20">
          <div className="mx-auto max-w-4xl px-4 text-center sm:px-6 space-y-4">
            <Badge variant="default">Platform Architecture</Badge>
            <h1 className="text-4xl font-extrabold tracking-tight sm:text-5xl">
              Built for modern multi-location fitness businesses
            </h1>
            <p className="mx-auto max-w-2xl text-lg text-muted-foreground">
              GymGrid gives facility owners operational precision while delivering a clean,
              self-service membership experience to every athlete and member.
            </p>
          </div>
        </section>

        <section className="mx-auto max-w-6xl px-4 py-16 sm:px-6 lg:px-8 space-y-12">
          <div className="grid grid-cols-1 gap-6 md:grid-cols-2">
            {PILLARS.map((pillar) => {
              const Icon = pillar.icon;
              return (
                <Card key={pillar.title}>
                  <CardHeader className="flex flex-row items-center gap-3 space-y-0">
                    <div className="flex h-9 w-9 items-center justify-center rounded-full border border-border bg-muted text-foreground">
                      <Icon className="h-4 w-4" />
                    </div>
                    <CardTitle className="text-base">{pillar.title}</CardTitle>
                  </CardHeader>
                  <CardContent className="text-sm text-muted-foreground leading-relaxed">
                    {pillar.description}
                  </CardContent>
                </Card>
              );
            })}
          </div>

          <Card className="bg-muted/30">
            <CardContent className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-6 p-8">
              <div className="space-y-2">
                <h2 className="text-xl font-bold">Core Capabilities Included</h2>
                <ul className="grid grid-cols-1 sm:grid-cols-2 gap-x-8 gap-y-2 text-sm text-muted-foreground">
                  {[
                    "Super Admin multi-gym provisioning",
                    "Overdue fee detection & reminders",
                    "Downloadable PDF fee receipts",
                    "Daily attendance check-in/check-out",
                    "Locker occupancy management",
                    "Full audit trail & CSV exports",
                  ].map((item) => (
                    <li key={item} className="flex items-center gap-2">
                      <CheckCircle2 className="h-4 w-4 text-emerald-700 dark:text-[#d9f99d] shrink-0" />
                      <span>{item}</span>
                    </li>
                  ))}
                </ul>
              </div>
              <Link href="/gyms" className={buttonVariants({ size: "lg" })}>
                Explore Gyms
              </Link>
            </CardContent>
          </Card>
        </section>
      </main>
      <Footer />
    </div>
  );
}
