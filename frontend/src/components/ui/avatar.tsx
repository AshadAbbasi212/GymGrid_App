import { cn } from "@/lib/utils";

const AVATAR_TONES = [
  "bg-[#efede7] text-[#161614] dark:bg-[#23252b] dark:text-[#f5f5f2]",
  "bg-[#e8ece8] text-[#14532d] dark:bg-[#1f2922] dark:text-[#d9f99d]",
  "bg-[#eae8e1] text-[#292524] dark:bg-[#242220] dark:text-[#e7e5e4]",
  "bg-[#e6e8ec] text-[#1e293b] dark:bg-[#1e222b] dark:text-[#e2e8f0]",
];

function getInitials(name: string): string {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return "?";
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return `${parts[0][0]}${parts[parts.length - 1][0]}`.toUpperCase();
}

function getTone(name: string): string {
  let hash = 0;
  for (let i = 0; i < name.length; i += 1) {
    hash = name.charCodeAt(i) + ((hash << 5) - hash);
  }
  return AVATAR_TONES[Math.abs(hash) % AVATAR_TONES.length];
}

export function Avatar({
  name,
  size = "md",
  className,
}: {
  name: string;
  size?: "sm" | "md" | "lg";
  className?: string;
}) {
  const sizes = {
    sm: "h-8 w-8 text-[11px]",
    md: "h-9 w-9 text-xs",
    lg: "h-12 w-12 text-sm",
  };
  return (
    <div
      className={cn(
        "flex shrink-0 items-center justify-center rounded-full border border-border font-semibold tracking-tight",
        getTone(name),
        sizes[size],
        className
      )}
      aria-hidden="true"
    >
      {getInitials(name)}
    </div>
  );
}
