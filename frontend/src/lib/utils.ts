import { type ClassValue, clsx } from "clsx";
import { twMerge } from "tailwind-merge";

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs));
}

export const SUPPORTED_CURRENCIES = [
  { code: "USD", label: "USD ($)" },
  { code: "PKR", label: "PKR (Rs)" },
  { code: "EUR", label: "EUR (€)" },
  { code: "GBP", label: "GBP (£)" },
  { code: "AED", label: "AED" },
  { code: "CAD", label: "CAD" },
  { code: "AUD", label: "AUD" },
  { code: "INR", label: "INR" },
] as const;

export function formatCurrency(
  amount: string | number | null | undefined,
  currency: string | null | undefined = "USD"
): string {
  const code = (currency || "USD").trim().toUpperCase();
  const num =
    amount === null || amount === undefined || amount === ""
      ? 0
      : typeof amount === "string"
        ? Number.parseFloat(amount)
        : amount;
  const safeNum = Number.isNaN(num) ? 0 : num;
  try {
    return new Intl.NumberFormat("en-US", {
      style: "currency",
      currency: code,
      minimumFractionDigits: 2,
    }).format(safeNum);
  } catch {
    return `${code} ${safeNum.toFixed(2)}`;
  }
}

export function formatDate(value: string | null | undefined): string {
  if (!value) return "—";
  const parsed = new Date(value.length === 10 ? `${value}T00:00:00` : value);
  if (Number.isNaN(parsed.getTime())) return value;
  return new Intl.DateTimeFormat("en-US", {
    year: "numeric",
    month: "short",
    day: "numeric",
  }).format(parsed);
}
