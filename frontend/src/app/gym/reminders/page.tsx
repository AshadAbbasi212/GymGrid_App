"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { BellRing, Mail, Play, Search, Sparkles } from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import { AppShell } from "@/components/app-shell";
import { Avatar } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { EmptyState } from "@/components/ui/empty-state";
import { Input } from "@/components/ui/input";
import { Pagination } from "@/components/ui/pagination";
import { Skeleton } from "@/components/ui/skeleton";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { ApiError, apiRequest } from "@/lib/api-client";
import type { PaginatedResponse, ReminderLogRead, ReminderRunSummary } from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";
import { cn } from "@/lib/utils";

const TYPE_TABS: { label: string; value: string }[] = [
  { label: "All Types", value: "" },
  { label: "Expiring Soon", value: "expiring_soon" },
  { label: "Overdue Fee", value: "overdue_fee" },
];

export default function GymRemindersPage() {
  const queryClient = useQueryClient();
  const [typeFilter, setTypeFilter] = useState("");
  const [search, setSearch] = useState("");
  const debouncedSearch = useDebouncedValue(search, 250);
  const [page, setPage] = useState(1);

  const logsQuery = useQuery({
    queryKey: ["gym-reminders", typeFilter, debouncedSearch, page],
    queryFn: () =>
      apiRequest<PaginatedResponse<ReminderLogRead>>("/reminders", {
        params: {
          reminder_type: typeFilter || undefined,
          search: debouncedSearch,
          page,
          page_size: 15,
        },
      }),
  });

  const runMutation = useMutation({
    mutationFn: () => apiRequest<ReminderRunSummary>("/reminders/run", { method: "POST" }),
    onSuccess: (res) => {
      void queryClient.invalidateQueries({ queryKey: ["gym-reminders"] });
      toast.success(
        `Sweep finished: ${res.emails_sent} sent (${res.expiring_flagged} expiring, ${res.overdue_flagged} overdue, ${res.skipped_recent} skipped recently)`
      );
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to run reminders");
    },
  });

  const logs = logsQuery.data?.items ?? [];

  return (
    <AppShell
      title="Renewal & Fee Reminders"
      subtitle="Automated outreach for memberships expiring within 7 days and overdue balances"
      actions={
        <Button size="sm" onClick={() => runMutation.mutate()} disabled={runMutation.isPending}>
          <Play className="h-4 w-4" />
          {runMutation.isPending ? "Running Sweep..." : "Run Reminder Sweep"}
        </Button>
      }
    >
      <Card>
        <CardContent className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 py-4">
          <div className="flex items-start gap-3">
            <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full border border-border bg-muted text-foreground">
              <Sparkles className="h-4 w-4" />
            </span>
            <div>
              <p className="text-sm font-semibold">Pluggable Scheduler Engine</p>
              <p className="text-xs text-muted-foreground mt-0.5">
                Daily sweeps automatically flag upcoming 7-day plan expirations and unpaid dues
                while deduplicating recent notifications.
              </p>
            </div>
          </div>
          <Badge variant="default" dot className="shrink-0 self-start sm:self-center">
            Auto + On-Demand
          </Badge>
        </CardContent>
      </Card>

      <Card>
        <CardHeader className="flex flex-col lg:flex-row lg:items-center justify-between gap-4 border-b border-border">
          <div>
            <CardTitle className="flex items-center gap-2">
              <BellRing className="h-4 w-4 text-muted-foreground" />
              Dispatched Reminders
            </CardTitle>
            <CardDescription>Audit history of outbound renewal and collection notices</CardDescription>
          </div>
          <div className="flex flex-col sm:flex-row sm:items-center gap-3">
            <div className="inline-flex rounded-xl bg-muted/80 p-1 border border-border/60">
              {TYPE_TABS.map((tab) => (
                <button
                  key={tab.label}
                  type="button"
                  onClick={() => {
                    setTypeFilter(tab.value);
                    setPage(1);
                  }}
                  className={cn(
                    "px-3 py-1.5 text-xs font-semibold rounded-lg transition-all",
                    typeFilter === tab.value
                      ? "bg-card text-foreground shadow-sm"
                      : "text-muted-foreground hover:text-foreground"
                  )}
                >
                  {tab.label}
                </button>
              ))}
            </div>
            <div className="relative sm:w-64">
              <Search className="absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
              <Input
                id="reminders-search"
                name="search"
                aria-label="Search reminder logs"
                placeholder="Search recipient or subject..."
                className="pl-9"
                value={search}
                onChange={(e) => {
                  setSearch(e.target.value);
                  setPage(1);
                }}
              />
            </div>
          </div>
        </CardHeader>
        <CardContent className="p-0">
          {logsQuery.isLoading ? (
            <div className="p-6 space-y-3">
              {[...Array(4)].map((_, i) => (
                <Skeleton key={i} className="h-14 w-full rounded-xl" />
              ))}
            </div>
          ) : logs.length === 0 ? (
            <EmptyState
              icon={<BellRing className="h-6 w-6" />}
              title="No reminders dispatched yet"
              description='Run an on-demand sweep to notify members whose memberships expire within 7 days or have overdue fees.'
              action={
                <Button
                  size="sm"
                  onClick={() => runMutation.mutate()}
                  disabled={runMutation.isPending}
                >
                  <Play className="h-4 w-4" />
                  Run Reminder Sweep
                </Button>
              }
            />
          ) : (
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Sent At</TableHead>
                  <TableHead>Member</TableHead>
                  <TableHead>Alert Type</TableHead>
                  <TableHead>Email Subject & Message</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {logs.map((log) => (
                  <TableRow key={log.id}>
                    <TableCell className="text-xs text-muted-foreground whitespace-nowrap tabular-nums">
                      {new Date(log.sent_at).toLocaleString()}
                    </TableCell>
                    <TableCell>
                      <div className="flex items-center gap-3">
                        <Avatar name={log.member_name} size="sm" />
                        <div className="min-w-0">
                          <p className="font-semibold text-foreground">{log.member_name}</p>
                          <p className="text-xs text-muted-foreground inline-flex items-center gap-1">
                            <Mail className="h-3 w-3" />
                            {log.recipient_email}
                          </p>
                        </div>
                      </div>
                    </TableCell>
                    <TableCell>
                      <Badge
                        dot
                        variant={log.reminder_type === "overdue_fee" ? "destructive" : "warning"}
                      >
                        {log.reminder_type === "overdue_fee" ? "Overdue Fee" : "Expiring Soon"}
                      </Badge>
                    </TableCell>
                    <TableCell className="max-w-md">
                      <p className="text-sm font-medium text-foreground">{log.subject}</p>
                      <p className="text-xs text-muted-foreground line-clamp-1 mt-0.5">
                        {log.message}
                      </p>
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          )}

          {logsQuery.data && logs.length > 0 && (
            <Pagination
              page={logsQuery.data.page}
              totalPages={logsQuery.data.total_pages}
              total={logsQuery.data.total}
              onPageChange={setPage}
            />
          )}
        </CardContent>
      </Card>
    </AppShell>
  );
}
