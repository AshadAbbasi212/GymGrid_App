"use client";

import { LogOut, Menu, Settings, X } from "lucide-react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { useState } from "react";
import { useAuth } from "@/components/providers";
import { ThemeToggle } from "@/components/theme-toggle";
import { Avatar } from "@/components/ui/avatar";
import { Button, buttonVariants } from "@/components/ui/button";
import { cn } from "@/lib/utils";

function getDashboardHref(role?: string) {
  if (role === "super_admin") return "/admin";
  if (role === "gym_admin") return "/gym";
  if (role === "member") return "/member";
  return "/login";
}

export function Navbar() {
  const { user, logout } = useAuth();
  const pathname = usePathname();
  const [mobileOpen, setMobileOpen] = useState(false);

  const publicLinks = [
    { href: "/about", label: "Platform" },
    { href: "/gyms", label: "Registered Gyms" },
    { href: "/request-gym", label: "Register a Gym" },
  ];

  return (
    <header className="sticky top-0 z-40 border-b border-border bg-background/90 backdrop-blur-md">
      <div className="mx-auto flex h-16 max-w-6xl items-center justify-between px-4 sm:px-6 lg:px-8">
        <div className="flex items-center gap-8">
          <Link href="/" className="group flex items-center gap-2.5 font-display font-bold text-lg tracking-tight">
            <span className="flex h-8 w-8 items-center justify-center rounded-full bg-primary text-primary-foreground text-xs font-black transition-transform group-hover:scale-105">
              G
            </span>
            <span>GymGrid</span>
          </Link>

          <nav className="hidden md:flex items-center gap-1">
            {publicLinks.map((link) => {
              const active = pathname === link.href;
              return (
                <Link
                  key={link.href}
                  href={link.href}
                  className={cn(
                    "rounded-full px-3.5 py-1.5 text-sm font-medium transition-colors",
                    active
                      ? "bg-muted text-foreground"
                      : "text-muted-foreground hover:text-foreground"
                  )}
                >
                  {link.label}
                </Link>
              );
            })}
          </nav>
        </div>

        <div className="hidden md:flex items-center gap-2">
          <ThemeToggle />
          {user ? (
            <div className="flex items-center gap-2 pl-2 border-l border-border">
              <Link
                href={getDashboardHref(user.role)}
                className={cn(
                  buttonVariants({ variant: "outline", size: "sm" }),
                  "rounded-full gap-2 pr-3 pl-1.5"
                )}
              >
                <Avatar name={user.full_name} size="sm" className="h-6 w-6 text-[10px]" />
                <span>Dashboard</span>
              </Link>
              <Link
                href="/settings"
                aria-label="Account settings"
                className={buttonVariants({ variant: "ghost", size: "icon" })}
              >
                <Settings className="h-4 w-4" />
              </Link>
              <Button variant="ghost" size="sm" onClick={() => void logout()}>
                <LogOut className="h-4 w-4" />
                Logout
              </Button>
            </div>
          ) : (
            <div className="flex items-center gap-2 pl-2 border-l border-border">
              <Link href="/login" className={buttonVariants({ variant: "ghost", size: "sm" })}>
                Sign In
              </Link>
              <Link
                href="/register"
                className={cn(buttonVariants({ size: "sm" }), "rounded-full px-4")}
              >
                Get Started
              </Link>
            </div>
          )}
        </div>

        <div className="flex items-center gap-2 md:hidden">
          <ThemeToggle />
          <Button
            variant="ghost"
            size="icon"
            onClick={() => setMobileOpen((prev) => !prev)}
            aria-label="Toggle menu"
          >
            {mobileOpen ? <X className="h-5 w-5" /> : <Menu className="h-5 w-5" />}
          </Button>
        </div>
      </div>

      {mobileOpen && (
        <div className="border-t border-border bg-card px-4 py-4 md:hidden space-y-3">
          <div className="flex flex-col space-y-1">
            {publicLinks.map((link) => (
              <Link
                key={link.href}
                href={link.href}
                onClick={() => setMobileOpen(false)}
                className={cn(
                  "rounded-xl px-3 py-2.5 text-sm font-medium",
                  pathname === link.href
                    ? "bg-muted text-foreground"
                    : "text-muted-foreground hover:bg-muted/60 hover:text-foreground"
                )}
              >
                {link.label}
              </Link>
            ))}
          </div>
          <div className="border-t border-border pt-3 flex flex-col gap-2">
            {user ? (
              <>
                <Link
                  href={getDashboardHref(user.role)}
                  onClick={() => setMobileOpen(false)}
                  className={cn(buttonVariants({ variant: "outline" }), "w-full")}
                >
                  Dashboard
                </Link>
                <Link
                  href="/settings"
                  onClick={() => setMobileOpen(false)}
                  className={cn(buttonVariants({ variant: "ghost" }), "w-full")}
                >
                  Account Settings
                </Link>
                <Button className="w-full" variant="destructive" onClick={() => void logout()}>
                  Logout
                </Button>
              </>
            ) : (
              <>
                <Link
                  href="/login"
                  onClick={() => setMobileOpen(false)}
                  className={cn(buttonVariants({ variant: "outline" }), "w-full")}
                >
                  Sign In
                </Link>
                <Link
                  href="/register"
                  onClick={() => setMobileOpen(false)}
                  className={cn(buttonVariants(), "w-full")}
                >
                  Register as Member
                </Link>
              </>
            )}
          </div>
        </div>
      )}
    </header>
  );
}
