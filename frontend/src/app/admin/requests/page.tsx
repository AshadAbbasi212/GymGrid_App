"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Check, ClipboardList, Mail, Phone, Search, X } from "lucide-react";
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
import type { GymRequestRead, PaginatedResponse, RequestStatus } from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";
import { cn, formatDate } from "@/lib/utils";

const STATUS_TABS: { label: string; value: string }[] = [
  { label: "All", value: "" },
  { label: "Pending", value: "pending" },
  { label: "Approved", value: "approved" },
  { label: "Rejected", value: "rejected" },
];

export default function GymRequestsPage() {
  const queryClient = useQueryClient();
  const [search, setSearch] = useState("");
  const debouncedSearch = useDebouncedValue(search, 250);
  const [statusFilter, setStatusFilter] = useState<string>("");
  const [page, setPage] = useState(1);

  const requestsQuery = useQuery({
    queryKey: ["gym-requests", debouncedSearch, statusFilter, page],
    queryFn: () =>
      apiRequest<PaginatedResponse<GymRequestRead>>("/gym-requests", {
        params: {
          search: debouncedSearch,
          status: statusFilter || undefined,
          page,
          page_size: 10,
        },
      }),
  });

  const updateMutation = useMutation({
    mutationFn: ({ id, status }: { id: number; status: RequestStatus }) =>
      apiRequest<GymRequestRead>(`/gym-requests/${id}`, {
        method: "PATCH",
        body: JSON.stringify({ status }),
      }),
    onSuccess: (updated) => {
      void queryClient.invalidateQueries({ queryKey: ["gym-requests"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      toast.success(`Request marked as ${updated.status}.`);
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to update request");
    },
  });

  const requests = requestsQuery.data?.items ?? [];

  return (
    <AppShell
      title="Gym Onboarding Requests"
      subtitle="Review and triage partnership applications submitted by prospective gym owners"
    >
      <Card>
        <CardHeader className="flex flex-col lg:flex-row lg:items-center justify-between gap-4 border-b border-border/60">
          <div>
            <CardTitle>Submitted Applications</CardTitle>
            <CardDescription>
              Approve qualified facilities or archive declined inquiries
            </CardDescription>
          </div>
          <div className="flex flex-col sm:flex-row sm:items-center gap-3">
            <div className="inline-flex rounded-xl bg-muted/80 p-1 border border-border/60">
              {STATUS_TABS.map((tab) => (
                <button
                  key={tab.label}
                  type="button"
                  onClick={() => {
                    setStatusFilter(tab.value);
                    setPage(1);
                  }}
                  className={cn(
                    "px-3 py-1.5 text-xs font-semibold rounded-lg transition-all",
                    statusFilter === tab.value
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
                id="requests-search"
                name="search"
                aria-label="Search requests"
                placeholder="Search contact or message..."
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
          {requestsQuery.isLoading ? (
            <div className="p-6 space-y-3">
              {[...Array(4)].map((_, i) => (
                <Skeleton key={i} className="h-16 w-full rounded-xl" />
              ))}
            </div>
          ) : requests.length === 0 ? (
            <EmptyState
              icon={<ClipboardList className="h-6 w-6" />}
              title="No onboarding requests"
              description={
                statusFilter || debouncedSearch
                  ? "No applications match the active filter criteria."
                  : "Incoming gym partnership inquiries will appear here for review."
              }
            />
          ) : (
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Applicant</TableHead>
                  <TableHead>Inquiry Details</TableHead>
                  <TableHead>Submitted</TableHead>
                  <TableHead>Status</TableHead>
                  <TableHead className="text-right">Decision</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {requests.map((req) => (
                  <TableRow key={req.id}>
                    <TableCell>
                      <div className="flex items-center gap-3">
                        <Avatar name={req.name} size="md" />
                        <div className="min-w-0">
                          <p className="font-semibold text-foreground">{req.name}</p>
                          <div className="flex flex-wrap items-center gap-x-3 gap-y-0.5 text-xs text-muted-foreground mt-0.5">
                            <span className="inline-flex items-center gap-1">
                              <Mail className="h-3 w-3" />
                              {req.email}
                            </span>
                            {req.phone && (
                              <span className="inline-flex items-center gap-1">
                                <Phone className="h-3 w-3" />
                                {req.phone}
                              </span>
                            )}
                          </div>
                        </div>
                      </div>
                    </TableCell>
                    <TableCell className="max-w-sm">
                      <p className="text-sm text-muted-foreground line-clamp-2 leading-relaxed">
                        {req.message}
                      </p>
                    </TableCell>
                    <TableCell className="text-sm text-muted-foreground whitespace-nowrap">
                      {formatDate(req.created_at)}
                    </TableCell>
                    <TableCell>
                      <Badge
                        dot
                        variant={
                          req.status === "approved"
                            ? "success"
                            : req.status === "rejected"
                              ? "destructive"
                              : "warning"
                        }
                      >
                        {req.status}
                      </Badge>
                    </TableCell>
                    <TableCell className="text-right space-x-1.5 whitespace-nowrap">
                      <Button
                        size="sm"
                        variant={req.status === "approved" ? "secondary" : "outline"}
                        disabled={req.status === "approved" || updateMutation.isPending}
                        aria-label={`Approve request from ${req.name}`}
                        onClick={() => updateMutation.mutate({ id: req.id, status: "approved" })}
                      >
                        <Check className="h-3.5 w-3.5 text-emerald-600" />
                        Approve
                      </Button>
                      <Button
                        size="sm"
                        variant="ghost"
                        disabled={req.status === "rejected" || updateMutation.isPending}
                        aria-label={`Reject request from ${req.name}`}
                        onClick={() => updateMutation.mutate({ id: req.id, status: "rejected" })}
                      >
                        <X className="h-3.5 w-3.5 text-rose-500" />
                        Reject
                      </Button>
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          )}
          {requestsQuery.data && (
            <Pagination
              page={requestsQuery.data.page}
              totalPages={requestsQuery.data.total_pages}
              total={requestsQuery.data.total}
              onPageChange={setPage}
            />
          )}
        </CardContent>
      </Card>
    </AppShell>
  );
}
