import { isValidElement, type ComponentType, type ReactNode } from "react";
import { cn } from "@/lib/utils";

export function EmptyState({
  icon,
  title,
  description,
  action,
  className,
}: {
  icon: ComponentType<{ className?: string }> | ReactNode;
  title: string;
  description: string;
  action?: ReactNode;
  className?: string;
}) {
  const IconComp =
    !isValidElement(icon) && (typeof icon === "function" || typeof icon === "object")
      ? (icon as ComponentType<{ className?: string }>)
      : null;

  return (
    <div
      className={cn(
        "flex flex-col items-center justify-center rounded-2xl border border-dashed border-border bg-muted/20 px-6 py-12 text-center",
        className
      )}
    >
      <div className="mb-3 flex h-12 w-12 items-center justify-center rounded-full bg-muted text-muted-foreground">
        {isValidElement(icon) ? icon : IconComp ? <IconComp className="h-6 w-6" /> : null}
      </div>
      <h3 className="text-base font-semibold">{title}</h3>
      <p className="mt-1 max-w-sm text-sm text-muted-foreground">{description}</p>
      {action && <div className="mt-4">{action}</div>}
    </div>
  );
}
