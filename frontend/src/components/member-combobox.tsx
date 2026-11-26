"use client";

import { useQuery } from "@tanstack/react-query";
import { Check, Search, X } from "lucide-react";
import { useEffect, useRef, useState } from "react";
import { Input } from "@/components/ui/input";
import { apiRequest } from "@/lib/api-client";
import type { MemberRead, PaginatedResponse } from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";
import { cn } from "@/lib/utils";

interface MemberComboboxProps {
  id?: string;
  value: string;
  onChange: (memberId: string, member?: MemberRead) => void;
  statusFilter?: string;
  placeholder?: string;
  ariaLabel?: string;
  className?: string;
}

export function MemberCombobox({
  id,
  value,
  onChange,
  statusFilter,
  placeholder = "Search member by name, email, or username...",
  ariaLabel = "Search member",
  className,
}: MemberComboboxProps) {
  const containerRef = useRef<HTMLDivElement>(null);
  const [open, setOpen] = useState(false);
  const [search, setSearch] = useState("");
  const [selectedLabel, setSelectedLabel] = useState("");
  const debouncedSearch = useDebouncedValue(search, 200);

  const membersQuery = useQuery({
    queryKey: ["member-combobox", statusFilter ?? "all", debouncedSearch],
    queryFn: () =>
      apiRequest<PaginatedResponse<MemberRead>>("/members", {
        params: {
          status: statusFilter || undefined,
          search: debouncedSearch || undefined,
          page: 1,
          page_size: 25,
          sort_by: "name",
          sort_dir: "asc",
        },
      }),
    enabled: open,
  });

  useEffect(() => {
    const handleClickOutside = (e: MouseEvent) => {
      if (containerRef.current && !containerRef.current.contains(e.target as Node)) {
        setOpen(false);
      }
    };
    document.addEventListener("mousedown", handleClickOutside);
    return () => document.removeEventListener("mousedown", handleClickOutside);
  }, []);

  const members = membersQuery.data?.items ?? [];

  const handleSelect = (member: MemberRead) => {
    setSelectedLabel(
      `${member.full_name}${member.membership_plan_name ? ` (${member.membership_plan_name})` : ""}`
    );
    setSearch("");
    setOpen(false);
    onChange(String(member.id), member);
  };

  const handleClear = () => {
    setSelectedLabel("");
    setSearch("");
    onChange("");
  };

  const displayText = open ? search : value ? selectedLabel || `Member #${value}` : search;

  return (
    <div ref={containerRef} className={cn("relative", className)}>
      <div className="relative">
        <Search className="pointer-events-none absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
        <Input
          id={id}
          aria-label={ariaLabel}
          autoComplete="off"
          placeholder={placeholder}
          className="pl-9 pr-8"
          value={displayText}
          onFocus={() => setOpen(true)}
          onChange={(e) => {
            setSearch(e.target.value);
            if (!open) setOpen(true);
          }}
        />
        {value && (
          <button
            type="button"
            onClick={handleClear}
            aria-label="Clear selected member"
            className="absolute right-2.5 top-2.5 rounded p-0.5 text-muted-foreground hover:text-foreground cursor-pointer"
          >
            <X className="h-4 w-4" />
          </button>
        )}
      </div>

      {open && (
        <div className="absolute z-50 mt-1.5 max-h-64 w-full overflow-y-auto rounded-xl border border-border bg-card p-1 shadow-lg">
          {membersQuery.isLoading ? (
            <p className="px-3 py-2.5 text-xs text-muted-foreground">Searching members...</p>
          ) : members.length === 0 ? (
            <p className="px-3 py-2.5 text-xs text-muted-foreground">
              No matching members found.
            </p>
          ) : (
            members.map((m) => {
              const isSelected = String(m.id) === value;
              return (
                <button
                  key={m.id}
                  type="button"
                  onClick={() => handleSelect(m)}
                  className={cn(
                    "flex w-full items-center justify-between gap-2 rounded-lg px-3 py-2 text-left text-sm transition-colors cursor-pointer",
                    isSelected
                      ? "bg-muted font-medium text-foreground"
                      : "hover:bg-muted/70 text-foreground"
                  )}
                >
                  <div className="min-w-0">
                    <p className="truncate font-medium">
                      {m.full_name}{" "}
                      <span className="font-mono text-xs text-muted-foreground">#{m.id}</span>
                    </p>
                    <p className="truncate text-xs text-muted-foreground">
                      {m.email}
                      {m.membership_plan_name ? ` · ${m.membership_plan_name}` : ""}
                    </p>
                  </div>
                  {isSelected && <Check className="h-4 w-4 shrink-0 text-emerald-600" />}
                </button>
              );
            })
          )}
        </div>
      )}
    </div>
  );
}
