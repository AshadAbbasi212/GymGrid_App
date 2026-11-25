import Link from "next/link";

export function Footer() {
  return (
    <footer className="mt-auto border-t border-border bg-card/60 py-12 text-sm text-muted-foreground">
      <div className="mx-auto max-w-6xl px-4 sm:px-6 lg:px-8">
        <div className="grid grid-cols-1 gap-8 md:grid-cols-4">
          <div className="md:col-span-2 space-y-3">
            <Link href="/" className="inline-flex items-center gap-2.5 font-display font-bold text-base text-foreground">
              <span className="flex h-7 w-7 items-center justify-center rounded-full bg-primary text-primary-foreground text-xs font-black">
                G
              </span>
              <span>GymGrid</span>
            </Link>
            <p className="max-w-sm leading-relaxed text-xs sm:text-sm">
              Multi-tenant athletic club infrastructure built for facility owners, front-desk teams,
              and members.
            </p>
            <div className="inline-flex items-center gap-2 rounded-full border border-border bg-muted/50 px-3 py-1 text-xs font-medium text-foreground">
              <span className="h-1.5 w-1.5 rounded-full bg-pulse" />
              Per-Gym Data Isolation &amp; Role Security
            </div>
          </div>

          <div>
            <h4 className="font-semibold text-foreground">Explore</h4>
            <ul className="mt-3 space-y-2">
              <li>
                <Link href="/" className="hover:text-foreground transition-colors">
                  Home
                </Link>
              </li>
              <li>
                <Link href="/about" className="hover:text-foreground transition-colors">
                  Platform Overview
                </Link>
              </li>
              <li>
                <Link href="/gyms" className="hover:text-foreground transition-colors">
                  Registered Gyms
                </Link>
              </li>
              <li>
                <Link href="/request-gym" className="hover:text-foreground transition-colors">
                  Register a Gym
                </Link>
              </li>
            </ul>
          </div>

          <div>
            <h4 className="font-semibold text-foreground">Portals</h4>
            <ul className="mt-3 space-y-2">
              <li>
                <Link href="/login" className="hover:text-foreground transition-colors">
                  Sign In
                </Link>
              </li>
              <li>
                <Link href="/register" className="hover:text-foreground transition-colors">
                  Member Signup
                </Link>
              </li>
              <li>
                <Link href="/member" className="hover:text-foreground transition-colors">
                  Member Portal
                </Link>
              </li>
              <li>
                <Link href="/gym" className="hover:text-foreground transition-colors">
                  Gym Admin Console
                </Link>
              </li>
            </ul>
          </div>
        </div>
        <div className="mt-10 flex flex-col sm:flex-row items-center justify-between gap-4 border-t border-border pt-6 text-xs">
          <p>&copy; {new Date().getFullYear()} GymGrid. All rights reserved.</p>
          <p>Powered by FastAPI + Next.js App Router</p>
        </div>
      </div>
    </footer>
  );
}
