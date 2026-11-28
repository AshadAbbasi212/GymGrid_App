"use client";

import { Check, ChevronDown, Search } from "lucide-react";
import { useEffect, useMemo, useRef, useState } from "react";
import { Input } from "@/components/ui/input";
import { cn, getAllCurrencies } from "@/lib/utils";

interface CurrencyComboboxProps {
  id?: string;
  value: string;
  onChange: (currencyCode: string) => void;
  ariaLabel?: string;
  className?: string;
}

export function CurrencyCombobox({
  id,
  value,
  onChange,
  ariaLabel = "Select currency",
  className,
}: CurrencyComboboxProps) {
  const containerRef = useRef<HTMLDivElement>(null);
  const searchInputRef = useRef<HTMLInputElement>(null);
  const [open, setOpen] = useState(false);
  const [query, setQuery] = useState("");

  const currencies = useMemo(() => getAllCurrencies(), []);
  const normalizedValue = (value || "USD").trim().toUpperCase();

  const selectedOption = useMemo(
    () =>
      currencies.find((c) => c.code === normalizedValue) ?? {
        code: normalizedValue,
        name: normalizedValue,
        symbol: normalizedValue,
        label: normalizedValue,
      },
    [currencies, normalizedValue]
  );

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    if (!q) return currencies;
    return currencies.filter(
      (c) =>
        c.code.toLowerCase().includes(q) ||
        c.name.toLowerCase().includes(q) ||
        c.symbol.toLowerCase().includes(q)
    );
  }, [currencies, query]);

  useEffect(() => {
    const handleOutside = (e: MouseEvent) => {
      if (containerRef.current && !containerRef.current.contains(e.target as Node)) {
        setOpen(false);
      }
    };
    document.addEventListener("mousedown", handleOutside);
    return () => document.removeEventListener("mousedown", handleOutside);
  }, []);

  useEffect(() => {
    if (open) {
      setTimeout(() => searchInputRef.current?.focus(), 0);
    }
  }, [open]);

  return (
    <div ref={containerRef} className={cn("relative", className)}>
      <button
        id={id}
        type="button"
        aria-label={ariaLabel}
        aria-expanded={open}
        onClick={() => setOpen((prev) => !prev)}
        className="flex h-10 w-full items-center justify-between gap-2 rounded-xl border border-border bg-background px-3 py-2 text-left text-sm text-foreground dark:bg-[#101113] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-foreground/25 cursor-pointer"
      >
        <span className="truncate">{selectedOption.label}</span>
        <ChevronDown className="h-4 w-4 shrink-0 text-muted-foreground" />
      </button>

      {open && (
        <div className="absolute z-50 mt-1.5 w-full min-w-[260px] rounded-xl border border-border bg-card shadow-lg">
          <div className="border-b border-border p-2">
            <div className="relative">
              <Search className="pointer-events-none absolute left-2.5 top-2.5 h-3.5 w-3.5 text-muted-foreground" />
              <Input
                ref={searchInputRef}
                aria-label="Search world currencies"
                placeholder="Search code or currency (e.g. PKR, Euro, Yen)..."
                className="h-8 pl-8 text-xs"
                value={query}
                onChange={(e) => setQuery(e.target.value)}
              />
            </div>
          </div>

          <div className="max-h-60 overflow-y-auto p-1">
            {filtered.length === 0 ? (
              <p className="px-3 py-2.5 text-xs text-muted-foreground">
                No matching currencies found.
              </p>
            ) : (
              filtered.map((c) => {
                const isSelected = c.code === normalizedValue;
                return (
                  <button
                    key={c.code}
                    type="button"
                    onClick={() => {
                      onChange(c.code);
                      setQuery("");
                      setOpen(false);
                    }}
                    className={cn(
                      "flex w-full items-center justify-between gap-2 rounded-lg px-2.5 py-2 text-left text-xs transition-colors cursor-pointer",
                      isSelected
                        ? "bg-muted font-semibold text-foreground"
                        : "text-foreground hover:bg-muted/70"
                    )}
                  >
                    <span className="truncate">
                      <span className="font-mono font-bold mr-1.5">{c.code}</span>
                      <span className="text-muted-foreground">{c.name}</span>
                      {c.symbol && c.symbol !== c.code ? ` (${c.symbol})` : ""}
                    </span>
                    {isSelected && <Check className="h-3.5 w-3.5 shrink-0 text-emerald-600" />}
                  </button>
                );
              })
            )}
          </div>
        </div>
      )}
    </div>
  );
}
