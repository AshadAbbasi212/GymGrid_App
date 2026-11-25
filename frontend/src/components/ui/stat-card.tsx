import { isValidElement, type ComponentType, type ReactNode } from "react";
import { cn } from "@/lib/utils";

type AccentColor = "indigo" | "emerald" | "amber" | "rose" | "sky";

const ACCENT_DOT: Record<AccentColor, string> = {
  indigo: "bg-pulse",
  emerald: "bg-emerald-600 dark:bg-lime-300",
  amber: "bg-amber-500 dark:bg-amber-300",
  rose: "bg-rose-600 dark:bg-rose-400",
  sky: "bg-foreground/60",
};

export function StatCard({
  label,
  value,
  subtext,
  icon,
  accent = "indigo",
  className,
}: {
  label: string;
  value: string | number;
  subtext?: string;
  icon: ComponentType<{ className?: string }> | ReactNode;
  accent?: AccentColor;
  className?: string;
}) {
  const IconComp =
    !isValidElement(icon) && (typeof icon === "function" || typeof icon === "object")
      ? (icon as ComponentType<{ className?: string }>)
      : null;

  return (
    <div className={cn("p-5 sm:p-6 bg-card", className)}>
      <div className="flex items-center justify-between gap-2">
        <div className="flex items-center gap-2 min-w-0">
          <span className={cn("h-1.5 w-1.5 rounded-full shrink-0", ACCENT_DOT[accent])} />
          <p className="text-[11px] font-medium uppercase tracking-wider text-muted-foreground truncate">
            {label}
          </p>
        </div>
        <span className="text-muted-foreground/70 shrink-0">
          {isValidElement(icon) ? icon : IconComp ? <IconComp className="h-4 w-4" /> : null}
        </span>
      </div>
      <p className="mt-2.5 font-display text-2xl sm:text-3xl font-bold tracking-tight tabular-nums truncate">
        {value}
      </p>
      {subtext && <p className="mt-1 text-xs text-muted-foreground truncate">{subtext}</p>}
    </div>
  );
}

export function MetricStrip({
  children,
  columns = 4,
  className,
}: {
  children: ReactNode;
  columns?: 3 | 4;
  className?: string;
}) {
  return (
    <div
      className={cn(
        "grid grid-cols-1 overflow-hidden rounded-2xl border border-border bg-card divide-y divide-border sm:grid-cols-2 lg:divide-y-0 lg:divide-x",
        columns === 3 ? "lg:grid-cols-3" : "lg:grid-cols-4",
        className
      )}
    >
      {children}
    </div>
  );
}
