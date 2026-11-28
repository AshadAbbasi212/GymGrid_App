"use client";

import {
  Activity,
  BarChart3,
  BellRing,
  Building2,
  CalendarCheck,
  ClipboardList,
  CreditCard,
  Dumbbell,
  History,
  KeyRound,
  LayoutDashboard,
  LogOut,
  Menu,
  Settings,
  ShieldCheck,
  ShoppingBag,
  UserCheck,
  UserCog,
  Users,
  X,
} from "lucide-react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { useState } from "react";
import { NotificationBell } from "@/components/notification-bell";
import { useAuth } from "@/components/providers";
import { ThemeToggle } from "@/components/theme-toggle";
import { Avatar } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";

interface NavItem {
  href: string;
  label: string;
  icon: React.ComponentType<{ className?: string }>;
}

interface NavGroup {
  section: string;
  items: NavItem[];
}

const SUPER_ADMIN_GROUPS: NavGroup[] = [
  {
    section: "Platform",
    items: [
      { href: "/admin", label: "Gyms Overview", icon: Building2 },
      { href: "/admin/gym-admins", label: "Gym Admins", icon: ShieldCheck },
      { href: "/admin/requests", label: "Gym Requests", icon: ClipboardList },
    ],
  },
  {
    section: "Account",
    items: [{ href: "/settings", label: "Settings", icon: Settings }],
  },
];

const GYM_ADMIN_GROUPS: NavGroup[] = [
  {
    section: "Operations",
    items: [
      { href: "/gym", label: "Dashboard", icon: LayoutDashboard },
      { href: "/gym/members", label: "Members", icon: Users },
      { href: "/gym/trainers", label: "Trainers", icon: UserCog },
      { href: "/gym/attendance", label: "Attendance", icon: CalendarCheck },
      { href: "/gym/lockers", label: "Lockers", icon: KeyRound },
    ],
  },
  {
    section: "Billing & Plans",
    items: [
      { href: "/gym/plans", label: "Membership Plans", icon: ClipboardList },
      { href: "/gym/payments", label: "Payments & Overdue", icon: CreditCard },
      { href: "/gym/store", label: "Supplements & POS", icon: ShoppingBag },
      { href: "/gym/reminders", label: "Reminders", icon: BellRing },
    ],
  },
  {
    section: "Insights & System",
    items: [
      { href: "/gym/reports", label: "Reports & Expenses", icon: BarChart3 },
      { href: "/gym/audit-logs", label: "Audit Logs", icon: History },
      { href: "/settings", label: "Settings", icon: Settings },
    ],
  },
];

const TRAINER_GROUPS: NavGroup[] = [
  {
    section: "Coaching Workspace",
    items: [{ href: "/trainer", label: "Trainer Dashboard", icon: Dumbbell }],
  },
  {
    section: "Account",
    items: [{ href: "/settings", label: "Settings", icon: Settings }],
  },
];

const MEMBER_GROUPS: NavGroup[] = [
  {
    section: "My Membership",
    items: [
      { href: "/member", label: "My Portal", icon: UserCheck },
      { href: "/member/workouts", label: "Body Metrics & AI", icon: Activity },
      { href: "/member/trainers", label: "Book Trainer", icon: UserCog },
      { href: "/member/shop", label: "Supplements & Snacks", icon: ShoppingBag },
      { href: "/member/change-plan", label: "Change / Renew Plan", icon: ClipboardList },
      { href: "/gyms", label: "Browse Gyms", icon: Building2 },
    ],
  },
  {
    section: "Account",
    items: [{ href: "/settings", label: "Settings", icon: Settings }],
  },
];

function SidebarContent({
  navGroups,
  pathname,
  userName,
  userEmail,
  roleLabel,
  onNavigate,
  onLogout,
}: {
  navGroups: NavGroup[];
  pathname: string;
  userName: string;
  userEmail: string;
  roleLabel: string;
  onNavigate?: () => void;
  onLogout: () => void;
}) {
  return (
    <div className="flex h-full flex-col">
      <div className="flex h-16 items-center justify-between border-b border-border px-5">
        <Link href="/" onClick={onNavigate} className="flex items-center gap-2.5 font-display font-bold text-base tracking-tight">
          <span className="flex h-7 w-7 items-center justify-center rounded-full bg-primary text-primary-foreground text-xs font-black">
            G
          </span>
          <span>GymGrid</span>
        </Link>
        <span className="font-mono text-[10px] uppercase tracking-wider text-muted-foreground border border-border rounded-full px-2 py-0.5">
          Club
        </span>
      </div>

      <nav className="flex-1 overflow-y-auto px-3 py-5 space-y-6">
        {navGroups.map((group) => (
          <div key={group.section} className="space-y-1">
            <p className="px-3 pb-1 text-[10px] font-semibold uppercase tracking-[0.14em] text-muted-foreground/80">
              {group.section}
            </p>
            <div className="space-y-0.5">
              {group.items.map((item) => {
                const Icon = item.icon;
                const active =
                  pathname === item.href ||
                  (item.href !== "/admin" &&
                    item.href !== "/gym" &&
                    item.href !== "/member" &&
                    pathname.startsWith(`${item.href}/`));
                return (
                  <Link
                    key={item.href}
                    href={item.href}
                    onClick={onNavigate}
                    className={cn(
                      "flex items-center justify-between gap-2 rounded-xl px-3 py-2 text-[13px] transition-colors",
                      active
                        ? "bg-muted text-foreground font-semibold"
                        : "text-muted-foreground font-medium hover:bg-muted/60 hover:text-foreground"
                    )}
                  >
                    <span className="flex items-center gap-2.5 min-w-0">
                      <Icon className={cn("h-4 w-4 shrink-0", active ? "text-foreground" : "text-muted-foreground")} />
                      <span className="truncate">{item.label}</span>
                    </span>
                    {active && <span className="h-1.5 w-1.5 rounded-full bg-pulse shrink-0" />}
                  </Link>
                );
              })}
            </div>
          </div>
        ))}
      </nav>

      <div className="border-t border-border p-3 space-y-2">
        <div className="flex items-center gap-2.5 rounded-xl bg-muted/50 border border-border/70 p-2.5">
          <Avatar name={userName} size="sm" />
          <div className="min-w-0 flex-1">
            <div className="flex items-center justify-between gap-1.5">
              <p className="truncate text-xs font-semibold">{userName}</p>
              <Badge variant="secondary" className="text-[10px] px-1.5 py-0 shrink-0 whitespace-nowrap">
                {roleLabel}
              </Badge>
            </div>
            <p className="truncate text-[11px] text-muted-foreground">{userEmail}</p>
          </div>
        </div>
        <Button
          variant="ghost"
          size="sm"
          className="w-full justify-start text-muted-foreground hover:text-foreground"
          onClick={onLogout}
        >
          <LogOut className="h-4 w-4" />
          Sign Out
        </Button>
      </div>
    </div>
  );
}

export function AppShell({
  title,
  subtitle,
  actions,
  children,
}: {
  title: string;
  subtitle?: string;
  actions?: React.ReactNode;
  children: React.ReactNode;
}) {
  const { user, isLoading, logout } = useAuth();
  const pathname = usePathname();
  const [sidebarOpen, setSidebarOpen] = useState(false);

  if (isLoading || !user) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-background text-sm text-muted-foreground">
        {isLoading ? "Loading workspace..." : "Redirecting to sign in..."}
      </div>
    );
  }

  const navGroups =
    user.role === "super_admin"
      ? SUPER_ADMIN_GROUPS
      : user.role === "gym_admin"
        ? GYM_ADMIN_GROUPS
        : user.role === "trainer"
          ? TRAINER_GROUPS
          : MEMBER_GROUPS;

  const roleBadgeLabel =
    user.role === "super_admin"
      ? "Super Admin"
      : user.role === "gym_admin"
        ? "Gym Admin"
        : user.role === "trainer"
          ? "Trainer"
          : "Member";

  return (
    <div className="flex min-h-screen bg-background">
      {/* Desktop Sidebar */}
      <aside className="hidden lg:flex lg:w-60 lg:flex-col lg:sticky lg:top-0 lg:h-screen border-r border-border bg-card">
        <SidebarContent
          navGroups={navGroups}
          pathname={pathname}
          userName={user.full_name}
          userEmail={user.email}
          roleLabel={roleBadgeLabel}
          onLogout={() => void logout()}
        />
      </aside>

      {/* Mobile Drawer */}
      {sidebarOpen && (
        <div className="fixed inset-0 z-50 flex lg:hidden">
          <div
            className="fixed inset-0 bg-slate-950/60 backdrop-blur-xs"
            onClick={() => setSidebarOpen(false)}
          />
          <aside className="relative z-10 flex w-72 flex-col bg-card border-r border-border shadow-2xl">
            <div className="absolute right-3 top-3.5 z-20">
              <Button
                variant="ghost"
                size="icon"
                onClick={() => setSidebarOpen(false)}
                aria-label="Close navigation"
              >
                <X className="h-5 w-5" />
              </Button>
            </div>
            <SidebarContent
              navGroups={navGroups}
              pathname={pathname}
              userName={user.full_name}
              userEmail={user.email}
              roleLabel={roleBadgeLabel}
              onNavigate={() => setSidebarOpen(false)}
              onLogout={() => void logout()}
            />
          </aside>
        </div>
      )}

      {/* Main Content */}
      <div className="flex flex-1 flex-col min-w-0">
        <header className="sticky top-0 z-30 flex min-h-16 flex-wrap sm:flex-nowrap items-center justify-between gap-2 border-b border-border bg-background/90 px-4 py-2.5 sm:py-0 sm:h-16 sm:px-6 lg:px-8 backdrop-blur-md">
          <div className="flex items-center gap-3 min-w-0 flex-1">
            <Button
              variant="ghost"
              size="icon"
              className="lg:hidden shrink-0"
              onClick={() => setSidebarOpen(true)}
              aria-label="Open navigation"
            >
              <Menu className="h-5 w-5" />
            </Button>
            <div className="min-w-0">
              <h1 className="truncate text-lg sm:text-xl font-bold tracking-tight">{title}</h1>
              {subtitle && (
                <p className="hidden sm:block truncate text-xs text-muted-foreground">{subtitle}</p>
              )}
            </div>
          </div>

          <div className="flex items-center gap-2 shrink-0 flex-wrap justify-end">
            {actions}
            <NotificationBell />
            <ThemeToggle />
          </div>
        </header>

        <main className="flex-1 p-4 sm:p-6 lg:p-8">
          <div className="mx-auto max-w-7xl space-y-6">{children}</div>
        </main>
      </div>
    </div>
  );
}
