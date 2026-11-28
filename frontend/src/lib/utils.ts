import { type ClassValue, clsx } from "clsx";
import { twMerge } from "tailwind-merge";

export interface CurrencyOption {
  code: string;
  name: string;
  symbol: string;
  label: string;
}

const PRIORITY_CURRENCY_CODES = [
  "USD",
  "PKR",
  "EUR",
  "GBP",
  "AED",
  "SAR",
  "CAD",
  "AUD",
  "INR",
  "JPY",
  "CNY",
  "CHF",
  "SGD",
  "MYR",
  "QAR",
  "KWD",
  "TRY",
  "ZAR",
  "BRL",
  "MXN",
];

// Complete ISO 4217 fallback list so every browser / SSR environment gets all world currencies
const ISO_4217_CODES: string[] = [
  "AED", "AFN", "ALL", "AMD", "ANG", "AOA", "ARS", "AUD", "AWG", "AZN",
  "BAM", "BBD", "BDT", "BGN", "BHD", "BIF", "BMD", "BND", "BOB", "BRL",
  "BSD", "BTN", "BWP", "BYN", "BZD", "CAD", "CDF", "CHF", "CLP", "CNY",
  "COP", "CRC", "CUP", "CVE", "CZK", "DJF", "DKK", "DOP", "DZD", "EGP",
  "ERN", "ETB", "EUR", "FJD", "FKP", "GBP", "GEL", "GHS", "GIP", "GMD",
  "GNF", "GTQ", "GYD", "HKD", "HNL", "HRK", "HTG", "HUF", "IDR", "ILS",
  "INR", "IQD", "IRR", "ISK", "JMD", "JOD", "JPY", "KES", "KGS", "KHR",
  "KMF", "KPW", "KRW", "KWD", "KYD", "KZT", "LAK", "LBP", "LKR", "LRD",
  "LSL", "LYD", "MAD", "MDL", "MGA", "MKD", "MMK", "MNT", "MOP", "MRU",
  "MUR", "MVR", "MWK", "MXN", "MYR", "MZN", "NAD", "NGN", "NIO", "NOK",
  "NPR", "NZD", "OMR", "PAB", "PEN", "PGK", "PHP", "PKR", "PLN", "PYG",
  "QAR", "RON", "RSD", "RUB", "RWF", "SAR", "SBD", "SCR", "SDG", "SEK",
  "SGD", "SHP", "SLE", "SOS", "SRD", "SSP", "STN", "SYP", "SZL", "THB",
  "TJS", "TMT", "TND", "TOP", "TRY", "TTD", "TWD", "TZS", "UAH", "UGX",
  "USD", "UYU", "UZS", "VES", "VND", "VUV", "WST", "XAF", "XCD", "XOF",
  "XPF", "YER", "ZAR", "ZMW", "ZWL",
];

function resolveCurrencyMetadata(code: string): CurrencyOption {
  let name = code;
  let symbol = code;
  try {
    if (typeof Intl !== "undefined" && typeof Intl.DisplayNames === "function") {
      const displayNames = new Intl.DisplayNames(["en"], { type: "currency" });
      name = displayNames.of(code) || code;
    }
  } catch {
    name = code;
  }
  try {
    const parts = new Intl.NumberFormat("en-US", {
      style: "currency",
      currency: code,
      currencyDisplay: "narrowSymbol",
    }).formatToParts(0);
    const symPart = parts.find((p) => p.type === "currency")?.value;
    if (symPart) {
      symbol = symPart;
    }
  } catch {
    symbol = code;
  }
  const suffix = symbol && symbol !== code ? ` (${symbol})` : "";
  return {
    code,
    name,
    symbol,
    label: `${code} — ${name}${suffix}`,
  };
}

let cachedCurrencies: CurrencyOption[] | null = null;

export function getAllCurrencies(): CurrencyOption[] {
  if (cachedCurrencies) return cachedCurrencies;

  let runtimeCodes: string[] = [];
  try {
    const intlWithSupported = Intl as typeof Intl & {
      supportedValuesOf?: (key: string) => string[];
    };
    if (typeof intlWithSupported.supportedValuesOf === "function") {
      runtimeCodes = intlWithSupported.supportedValuesOf("currency");
    }
  } catch {
    runtimeCodes = [];
  }

  const mergedCodes = Array.from(new Set([...PRIORITY_CURRENCY_CODES, ...ISO_4217_CODES, ...runtimeCodes]))
    .map((c) => c.trim().toUpperCase())
    .filter((c) => /^[A-Z]{3}$/.test(c));

  const priorityRank = new Map(PRIORITY_CURRENCY_CODES.map((c, idx) => [c, idx]));
  mergedCodes.sort((a, b) => {
    const ra = priorityRank.get(a);
    const rb = priorityRank.get(b);
    if (ra !== undefined && rb !== undefined) return ra - rb;
    if (ra !== undefined) return -1;
    if (rb !== undefined) return 1;
    return a.localeCompare(b);
  });

  cachedCurrencies = mergedCodes.map(resolveCurrencyMetadata);
  return cachedCurrencies;
}

export const SUPPORTED_CURRENCIES: CurrencyOption[] = getAllCurrencies();

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs));
}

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
