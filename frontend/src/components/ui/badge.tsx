import * as React from "react";
import { cva, type VariantProps } from "class-variance-authority";
import { cn } from "@/lib/utils";

const badgeVariants = cva(
  "inline-flex items-center gap-1.5 rounded-full px-2.5 py-0.5 text-[11px] font-medium ring-1 ring-inset transition-colors",
  {
    variants: {
      variant: {
        default:
          "bg-muted/80 text-foreground ring-border",
        success:
          "bg-emerald-50 text-emerald-800 ring-emerald-600/20 dark:bg-lime-400/10 dark:text-lime-300 dark:ring-lime-400/20",
        warning:
          "bg-amber-50 text-amber-800 ring-amber-600/20 dark:bg-amber-400/10 dark:text-amber-300 dark:ring-amber-400/20",
        destructive:
          "bg-rose-50 text-rose-800 ring-rose-600/20 dark:bg-rose-400/10 dark:text-rose-300 dark:ring-rose-400/20",
        secondary:
          "bg-muted text-muted-foreground ring-border",
      },
    },
    defaultVariants: {
      variant: "default",
    },
  }
);

export interface BadgeProps
  extends React.HTMLAttributes<HTMLSpanElement>,
    VariantProps<typeof badgeVariants> {
  dot?: boolean;
}

export function Badge({ className, variant, dot, children, ...props }: BadgeProps) {
  const dotColor =
    variant === "success"
      ? "bg-emerald-600 dark:bg-lime-300"
      : variant === "warning"
        ? "bg-amber-500 dark:bg-amber-300"
        : variant === "destructive"
          ? "bg-rose-600 dark:bg-rose-400"
          : variant === "secondary"
            ? "bg-muted-foreground"
            : "bg-pulse";

  return (
    <span className={cn(badgeVariants({ variant }), className)} {...props}>
      {dot && <span className={cn("h-1.5 w-1.5 rounded-full", dotColor)} />}
      {children}
    </span>
  );
}
