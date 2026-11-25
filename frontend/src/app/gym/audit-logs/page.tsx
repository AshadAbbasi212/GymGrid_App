"use client";

import { useQuery } from "@tanstack/react-query";
import { History, Search } from "lucide-react";
import { useState } from "react";
import { AppShell } from "@/components/app-shell";
import { Avatar } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { EmptyState } from "@/components/ui/empty-state";
import { Input } from "@/components/ui/input";
import { Pagination } from "@/components/ui/pagination";
import { Select } from "@/components/ui/select";
import { Skeleton } from "@/components/ui/skeleton";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { apiRequest } from "@/lib/api-client";
import type { AuditLogRead, PaginatedResponse } from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";

function parseChanges(raw: string | null | undefined): [string, string][] | null {
  if (!raw) return null;
  try {
    const parsed = JSON.parse(raw) as Record<string, unknown>;
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return null;
    const entries = Object.entries(parsed).map(([k, v]): [string, string] => [
      k.replace(/_/g, " "),
      typeof v === "object" && v !== null ? JSON.stringify(v) : String(v ?? "—"),
    ]);
    return entries.length > 0 ? entries : null;
  } catch {
    return null;
  }
}

function getActionVariant(
  action: string
): "success" | "destructive" | "warning" | "default" | "secondary" {
  if (action === "create" || action === "activate") return "success";
  if (action === "delete") return "destructive";
  if (action === "deactivate") return "warning";
  return "default";
}

export default function GymAuditLogsPage() {
  const [entityType, setEntityType] = useState("");
  const [action, setAction] = useState("");
  const [search, setSearch] = useState("");
  const debouncedSearch = useDebouncedValue(search, 250);
  const [page, setPage] = useState(1);

  const logsQuery = useQuery({
    queryKey: ["gym-audit-logs", entityType, action, debouncedSearch, page],
    queryFn: () =>
      apiRequest<PaginatedResponse<AuditLogRead>>("/audit-logs", {
        params: {
          entity_type: entityType || undefined,
          action: action || undefined,
          search: debouncedSearch,
          page,
          page_size: 20,
        },
      }),
  });

  const logs = logsQuery.data?.items ?? [];

  return (
    <AppShell
      title="Audit Trail"
      subtitle="Immutable activity history for changes to members, plans, and billing transactions"
    >
      <Card>
        <CardHeader className="flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between border-b border-border/60">
          <div>
            <CardTitle className="flex items-center gap-2 text-base">
              <History className="h-4 w-4 text-muted-foreground" />
              Facility Events
            </CardTitle>
            <CardDescription>Track who modified records and inspect structured diffs</CardDescription>
          </div>
          <div className="flex flex-col sm:flex-row gap-2.5">
            <Select
              id="audit-entity-filter"
              name="entity_type"
              aria-label="Filter by entity type"
              value={entityType}
              onChange={(e) => {
                setEntityType(e.target.value);
                setPage(1);
              }}
              className="sm:w-36"
            >
              <option value="">All Entities</option>
              <option value="member">Members</option>
              <option value="plan">Plans</option>
              <option value="payment">Payments</option>
            </Select>
            <Select
              id="audit-action-filter"
              name="action"
              aria-label="Filter by action type"
              value={action}
              onChange={(e) => {
                setAction(e.target.value);
                setPage(1);
              }}
              className="sm:w-40"
            >
              <option value="">All Actions</option>
              <option value="create">Create</option>
              <option value="update">Update</option>
              <option value="assign_plan">Assign Plan</option>
              <option value="activate">Activate</option>
              <option value="deactivate">Deactivate</option>
              <option value="delete">Delete</option>
            </Select>
            <div className="relative sm:w-64">
              <Search className="absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
              <Input
                id="audit-search"
                name="search"
                aria-label="Search audit events"
                placeholder="Search actor or summary..."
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
              {[...Array(5)].map((_, i) => (
                <Skeleton key={i} className="h-14 w-full rounded-xl" />
              ))}
            </div>
          ) : logs.length === 0 ? (
            <EmptyState
              icon={<History className="h-6 w-6" />}
              title="No audit events found"
              description={
                debouncedSearch || entityType || action
                  ? "No logged mutations matched your selected filters."
                  : "Changes to members, plans, and payments will appear here automatically."
              }
            />
          ) : (
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Timestamp</TableHead>
                  <TableHead>Actor</TableHead>
                  <TableHead>Entity</TableHead>
                  <TableHead>Action</TableHead>
                  <TableHead>Summary & Changes</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {logs.map((log) => {
                  const changes = parseChanges(log.changes_json);
                  return (
                    <TableRow key={log.id}>
                      <TableCell className="text-xs text-muted-foreground whitespace-nowrap tabular-nums">
                        {new Date(log.created_at).toLocaleString()}
                      </TableCell>
                      <TableCell>
                        <div className="flex items-center gap-2">
                          <Avatar name={log.actor_username} size="sm" />
                          <span className="font-medium text-sm">@{log.actor_username}</span>
                        </div>
                      </TableCell>
                      <TableCell>
                        <Badge variant="secondary" className="font-mono">
                          {log.entity_type} #{log.entity_id}
                        </Badge>
                      </TableCell>
                      <TableCell>
                        <Badge dot variant={getActionVariant(log.action)}>
                          {log.action.replace(/_/g, " ")}
                        </Badge>
                      </TableCell>
                      <TableCell>
                        <p className="text-sm font-medium text-foreground">{log.summary}</p>
                        {changes ? (
                          <div className="mt-1.5 flex flex-wrap gap-1.5">
                            {changes.slice(0, 5).map(([key, val]) => (
                              <span
                                key={key}
                                className="inline-flex items-center gap-1 rounded-md bg-muted/80 px-2 py-0.5 text-[11px] font-mono text-muted-foreground border border-border/50"
                              >
                                <span className="font-semibold text-foreground">{key}:</span>
                                <span className="truncate max-w-[160px]">{val}</span>
                              </span>
                            ))}
                          </div>
                        ) : (
                          log.changes_json && (
                            <p className="mt-1 font-mono text-xs text-muted-foreground truncate max-w-md">
                              {log.changes_json}
                            </p>
                          )
                        )}
                      </TableCell>
                    </TableRow>
                  );
                })}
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
