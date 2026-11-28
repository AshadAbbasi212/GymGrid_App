"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Layers, LayoutGrid, List, Lock, LockOpen, Pencil, Plus, Search, Trash2, Unlink, UserPlus, KeyRound } from "lucide-react";
import { useState } from "react";
import { useForm, useWatch } from "react-hook-form";
import { toast } from "sonner";
import { z } from "zod";
import { AppShell } from "@/components/app-shell";
import { MemberCombobox } from "@/components/member-combobox";
import { Avatar } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import { Dialog } from "@/components/ui/dialog";
import { EmptyState } from "@/components/ui/empty-state";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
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
import { ApiError, apiRequest } from "@/lib/api-client";
import type { LockerBulkCreateResponse, LockerRead, PaginatedResponse } from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";
import { cn } from "@/lib/utils";

const lockerSchema = z.object({
  locker_number: z.string().min(1, "Locker number is required").max(20),
});

const assignSchema = z.object({
  member_id: z.string().min(1, "Please select a member"),
});

type LockerValues = z.infer<typeof lockerSchema>;
type AssignValues = z.infer<typeof assignSchema>;

const AVAIL_TABS: { label: string; value: string }[] = [
  { label: "All", value: "" },
  { label: "Available", value: "true" },
  { label: "Occupied", value: "false" },
];

export default function GymLockersPage() {
  const queryClient = useQueryClient();
  const [search, setSearch] = useState("");
  const debouncedSearch = useDebouncedValue(search, 250);
  const [availFilter, setAvailFilter] = useState("");
  const [viewMode, setViewMode] = useState<"grid" | "table">("grid");
  const [page, setPage] = useState(1);

  const [formOpen, setFormOpen] = useState(false);
  const [bulkOpen, setBulkOpen] = useState(false);
  const [bulkCount, setBulkCount] = useState("20");
  const [bulkPrefix, setBulkPrefix] = useState("L-");
  const [bulkStart, setBulkStart] = useState("1");
  const [bulkZeroPad, setBulkZeroPad] = useState("2");
  const [editingLocker, setEditingLocker] = useState<LockerRead | null>(null);
  const [assigningLocker, setAssigningLocker] = useState<LockerRead | null>(null);

  const lockersQuery = useQuery({
    queryKey: ["gym-lockers", debouncedSearch, availFilter, page],
    queryFn: () =>
      apiRequest<PaginatedResponse<LockerRead>>("/lockers", {
        params: {
          search: debouncedSearch,
          is_available: availFilter === "" ? undefined : availFilter === "true",
          page,
          page_size: 20,
        },
      }),
  });

  const lockerForm = useForm<LockerValues>({
    resolver: zodResolver(lockerSchema),
    defaultValues: { locker_number: "" },
  });

  const assignForm = useForm<AssignValues>({
    resolver: zodResolver(assignSchema),
    defaultValues: { member_id: "" },
  });
  const selectedAssignMemberId = useWatch({ control: assignForm.control, name: "member_id" });

  const saveLockerMutation = useMutation({
    mutationFn: (values: LockerValues) =>
      editingLocker
        ? apiRequest<LockerRead>(`/lockers/${editingLocker.id}`, {
            method: "PATCH",
            body: JSON.stringify(values),
          })
        : apiRequest<LockerRead>("/lockers", {
            method: "POST",
            body: JSON.stringify(values),
          }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-lockers"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      setFormOpen(false);
      toast.success(editingLocker ? "Locker updated." : "Locker added.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to save locker");
    },
  });

  const assignMutation = useMutation({
    mutationFn: (values: AssignValues) =>
      apiRequest<LockerRead>(`/lockers/${assigningLocker?.id}/assign`, {
        method: "POST",
        body: JSON.stringify({ member_id: Number(values.member_id) }),
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-lockers"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-members-for-lockers"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      setAssigningLocker(null);
      toast.success("Locker assigned.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to assign locker");
    },
  });

  const unassignMutation = useMutation({
    mutationFn: (lockerId: number) =>
      apiRequest<LockerRead>(`/lockers/${lockerId}/unassign`, { method: "POST" }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-lockers"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-members-for-lockers"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      toast.success("Locker unassigned.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to unassign locker");
    },
  });

  const deleteMutation = useMutation({
    mutationFn: (lockerId: number) => apiRequest(`/lockers/${lockerId}`, { method: "DELETE" }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-lockers"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      toast.success("Locker deleted.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to delete locker");
    },
  });

  const bulkMutation = useMutation({
    mutationFn: () =>
      apiRequest<LockerBulkCreateResponse>("/lockers/bulk", {
        method: "POST",
        body: JSON.stringify({
          count: Number(bulkCount),
          prefix: bulkPrefix,
          start_number: Number(bulkStart) || 1,
          zero_pad: Number(bulkZeroPad) || 0,
        }),
      }),
    onSuccess: (res) => {
      void queryClient.invalidateQueries({ queryKey: ["gym-lockers"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-lockers-available"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      setBulkOpen(false);
      toast.success(res.message);
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Bulk locker creation failed");
    },
  });

  const safeCount = Math.max(1, Math.min(500, Number(bulkCount) || 1));
  const safeStart = Math.max(1, Number(bulkStart) || 1);
  const safePad = Math.max(0, Math.min(5, Number(bulkZeroPad) || 0));
  const endNum = safeStart + safeCount - 1;
  const padWidth = safePad > 0 ? Math.max(safePad, String(endNum).length) : 0;
  const previewFirst = `${bulkPrefix.trim()}${padWidth > 0 ? String(safeStart).padStart(padWidth, "0") : safeStart}`;
  const previewLast = `${bulkPrefix.trim()}${padWidth > 0 ? String(endNum).padStart(padWidth, "0") : endNum}`;

  const lockers = lockersQuery.data?.items ?? [];

  return (
    <AppShell
      title="Locker Matrix"
      subtitle="Monitor facility storage, assign units to athletes, and bulk-provision locker banks"
      actions={
        <div className="flex flex-wrap gap-2">
          <Button variant="outline" size="sm" onClick={() => setBulkOpen(true)}>
            <Layers className="h-4 w-4" />
            Bulk Add Lockers
          </Button>
          <Button
            size="sm"
            onClick={() => {
              setEditingLocker(null);
              lockerForm.reset({ locker_number: "" });
              setFormOpen(true);
            }}
          >
            <Plus className="h-4 w-4" />
            Add Locker
          </Button>
        </div>
      }
    >
      {/* Controls Bar */}
      <Card>
        <CardContent className="flex flex-col lg:flex-row lg:items-center justify-between gap-3 py-4">
          <div className="flex flex-col sm:flex-row sm:items-center gap-3">
            <div className="inline-flex rounded-xl bg-muted/80 p-1 border border-border/60">
              {AVAIL_TABS.map((tab) => (
                <button
                  key={tab.label}
                  type="button"
                  onClick={() => {
                    setAvailFilter(tab.value);
                    setPage(1);
                  }}
                  className={cn(
                    "px-3 py-1.5 text-xs font-semibold rounded-lg transition-all",
                    availFilter === tab.value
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
                id="lockers-search"
                name="search"
                aria-label="Search lockers"
                placeholder="Search locker #..."
                className="pl-9"
                value={search}
                onChange={(e) => {
                  setSearch(e.target.value);
                  setPage(1);
                }}
              />
            </div>
          </div>

          <div className="inline-flex rounded-xl bg-muted/80 p-1 border border-border/60 self-start lg:self-auto">
            <button
              type="button"
              aria-label="Grid view"
              onClick={() => setViewMode("grid")}
              className={cn(
                "inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-semibold rounded-lg transition-all",
                viewMode === "grid"
                  ? "bg-card text-foreground shadow-sm"
                  : "text-muted-foreground hover:text-foreground"
              )}
            >
              <LayoutGrid className="h-3.5 w-3.5" />
              Grid
            </button>
            <button
              type="button"
              aria-label="Table view"
              onClick={() => setViewMode("table")}
              className={cn(
                "inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-semibold rounded-lg transition-all",
                viewMode === "table"
                  ? "bg-card text-foreground shadow-sm"
                  : "text-muted-foreground hover:text-foreground"
              )}
            >
              <List className="h-3.5 w-3.5" />
              Table
            </button>
          </div>
        </CardContent>
      </Card>

      {lockersQuery.isLoading ? (
        <div className="grid grid-cols-2 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-5 gap-4">
          {[...Array(8)].map((_, i) => (
            <Skeleton key={i} className="h-44 w-full rounded-2xl" />
          ))}
        </div>
      ) : lockers.length === 0 ? (
        <Card>
          <EmptyState
            icon={<KeyRound className="h-6 w-6" />}
            title="No lockers found"
            description={
              debouncedSearch || availFilter
                ? "No lockers matched the active status or number search."
                : "Add facility lockers to begin assigning them to active members."
            }
            action={
              !debouncedSearch && !availFilter ? (
                <Button
                  size="sm"
                  onClick={() => {
                    setEditingLocker(null);
                    lockerForm.reset({ locker_number: "" });
                    setFormOpen(true);
                  }}
                >
                  <Plus className="h-4 w-4" />
                  Add First Locker
                </Button>
              ) : undefined
            }
          />
        </Card>
      ) : viewMode === "grid" ? (
        <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-4">
          {lockers.map((locker) => (
            <Card
              key={locker.id}
              className={cn(
                "flex flex-col justify-between transition-colors hover:border-foreground/30 border-t-2",
                locker.is_available
                  ? "border-t-emerald-600 dark:border-t-[#d9f99d]"
                  : "border-t-foreground/50 bg-muted/20"
              )}
            >
              <CardContent className="p-4 space-y-4">
                <div className="flex items-start justify-between gap-2">
                  <div className="flex items-center gap-2.5">
                    <span
                      className={cn(
                        "flex h-9 w-9 items-center justify-center rounded-xl border border-border",
                        locker.is_available
                          ? "bg-emerald-50 text-emerald-700 dark:bg-lime-400/10 dark:text-[#d9f99d]"
                          : "bg-muted text-foreground"
                      )}
                    >
                      {locker.is_available ? (
                        <LockOpen className="h-4 w-4" />
                      ) : (
                        <Lock className="h-4 w-4" />
                      )}
                    </span>
                    <div>
                      <p className="font-mono font-bold text-base">#{locker.locker_number}</p>
                      <Badge
                        dot
                        variant={locker.is_available ? "success" : "secondary"}
                        className="mt-0.5"
                      >
                        {locker.is_available ? "Available" : "Occupied"}
                      </Badge>
                    </div>
                  </div>
                  <div className="flex items-center gap-0.5">
                    <Button
                      variant="ghost"
                      size="icon"
                      className="h-7 w-7"
                      aria-label={`Edit locker #${locker.locker_number}`}
                      onClick={() => {
                        setEditingLocker(locker);
                        lockerForm.reset({ locker_number: locker.locker_number });
                        setFormOpen(true);
                      }}
                    >
                      <Pencil className="h-3.5 w-3.5" />
                    </Button>
                    {locker.is_available && (
                      <Button
                        variant="ghost"
                        size="icon"
                        className="h-7 w-7"
                        aria-label={`Delete locker #${locker.locker_number}`}
                        onClick={() => {
                          if (window.confirm(`Delete locker #${locker.locker_number}?`)) {
                            deleteMutation.mutate(locker.id);
                          }
                        }}
                      >
                        <Trash2 className="h-3.5 w-3.5 text-rose-500" />
                      </Button>
                    )}
                  </div>
                </div>

                {locker.assigned_member_name ? (
                  <div className="flex items-center gap-2.5 rounded-xl bg-muted/60 px-3 py-2 border border-border/50">
                    <Avatar name={locker.assigned_member_name} size="sm" />
                    <div className="min-w-0">
                      <p className="text-[11px] uppercase tracking-wider text-muted-foreground font-semibold">
                        Assigned To
                      </p>
                      <p className="text-xs font-semibold truncate">
                        {locker.assigned_member_name}
                      </p>
                    </div>
                  </div>
                ) : (
                  <div className="rounded-xl border border-dashed border-border px-3 py-2.5 text-xs text-muted-foreground text-center">
                    Ready for member assignment
                  </div>
                )}

                <div>
                  {locker.is_available ? (
                    <Button
                      size="sm"
                      variant="outline"
                      className="w-full"
                      onClick={() => {
                        setAssigningLocker(locker);
                        assignForm.reset({ member_id: "" });
                      }}
                    >
                      <UserPlus className="h-3.5 w-3.5 text-foreground" />
                      Assign Member
                    </Button>
                  ) : (
                    <Button
                      size="sm"
                      variant="outline"
                      className="w-full"
                      onClick={() => unassignMutation.mutate(locker.id)}
                    >
                      <Unlink className="h-3.5 w-3.5" />
                      Unassign Locker
                    </Button>
                  )}
                </div>
              </CardContent>
            </Card>
          ))}
        </div>
      ) : (
        <Card>
          <CardContent className="p-0">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Locker #</TableHead>
                  <TableHead>Status</TableHead>
                  <TableHead>Assigned Member</TableHead>
                  <TableHead className="text-right">Actions</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {lockers.map((locker) => (
                  <TableRow key={locker.id}>
                    <TableCell>
                      <span className="inline-flex items-center gap-2 font-mono font-bold">
                        <KeyRound className="h-4 w-4 text-muted-foreground" />#
                        {locker.locker_number}
                      </span>
                    </TableCell>
                    <TableCell>
                      <Badge dot variant={locker.is_available ? "success" : "secondary"}>
                        {locker.is_available ? "Available" : "Occupied"}
                      </Badge>
                    </TableCell>
                    <TableCell>
                      {locker.assigned_member_name ? (
                        <div className="flex items-center gap-2">
                          <Avatar name={locker.assigned_member_name} size="sm" />
                          <span className="font-medium text-sm">
                            {locker.assigned_member_name}
                          </span>
                        </div>
                      ) : (
                        <span className="text-xs text-muted-foreground">Unassigned</span>
                      )}
                    </TableCell>
                    <TableCell className="text-right whitespace-nowrap space-x-1">
                      {locker.is_available ? (
                        <Button
                          size="sm"
                          variant="outline"
                          onClick={() => {
                            setAssigningLocker(locker);
                            assignForm.reset({ member_id: "" });
                          }}
                        >
                          Assign
                        </Button>
                      ) : (
                        <Button
                          size="sm"
                          variant="outline"
                          onClick={() => unassignMutation.mutate(locker.id)}
                        >
                          <Unlink className="h-3.5 w-3.5" />
                          Unassign
                        </Button>
                      )}
                      <Button
                        variant="ghost"
                        size="icon"
                        aria-label={`Edit locker #${locker.locker_number}`}
                        onClick={() => {
                          setEditingLocker(locker);
                          lockerForm.reset({ locker_number: locker.locker_number });
                          setFormOpen(true);
                        }}
                      >
                        <Pencil className="h-4 w-4" />
                      </Button>
                      {locker.is_available && (
                        <Button
                          variant="ghost"
                          size="icon"
                          aria-label={`Delete locker #${locker.locker_number}`}
                          onClick={() => {
                            if (window.confirm(`Delete locker #${locker.locker_number}?`)) {
                              deleteMutation.mutate(locker.id);
                            }
                          }}
                        >
                          <Trash2 className="h-4 w-4 text-rose-500" />
                        </Button>
                      )}
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </CardContent>
        </Card>
      )}

      {lockersQuery.data && lockers.length > 0 && (
        <Pagination
          page={lockersQuery.data.page}
          totalPages={lockersQuery.data.total_pages}
          total={lockersQuery.data.total}
          onPageChange={setPage}
        />
      )}

      <Dialog
        open={formOpen}
        onClose={() => setFormOpen(false)}
        title={editingLocker ? "Rename Locker Unit" : "Add Locker Unit"}
        description="Assign a unique locker number identifier for this facility."
      >
        <form
          onSubmit={lockerForm.handleSubmit((vals) => saveLockerMutation.mutate(vals))}
          className="space-y-4"
        >
          <div className="space-y-1.5">
            <Label htmlFor="locker-number-input">Locker Number</Label>
            <Input
              id="locker-number-input"
              placeholder="e.g. A-101"
              {...lockerForm.register("locker_number")}
            />
            {lockerForm.formState.errors.locker_number && (
              <p className="text-xs text-rose-500">
                {lockerForm.formState.errors.locker_number.message}
              </p>
            )}
          </div>
          <div className="flex justify-end gap-2 pt-3 border-t border-border/60">
            <Button type="button" variant="outline" onClick={() => setFormOpen(false)}>
              Cancel
            </Button>
            <Button type="submit" disabled={saveLockerMutation.isPending}>
              {saveLockerMutation.isPending ? "Saving..." : "Save Locker"}
            </Button>
          </div>
        </form>
      </Dialog>

      <Dialog
        open={Boolean(assigningLocker)}
        onClose={() => setAssigningLocker(null)}
        title={`Assign Locker #${assigningLocker?.locker_number ?? ""}`}
        description="Select an eligible member who does not currently hold a locker."
      >
        <form
          onSubmit={assignForm.handleSubmit((vals) => assignMutation.mutate(vals))}
          className="space-y-4"
        >
          <div className="space-y-1.5">
            <Label htmlFor="assign-locker-member">Search Member</Label>
            <MemberCombobox
              id="assign-locker-member"
              ariaLabel="Search member to assign locker"
              placeholder="Search member by name, email, or username..."
              value={selectedAssignMemberId}
              onChange={(id) => assignForm.setValue("member_id", id, { shouldValidate: true })}
            />
            {assignForm.formState.errors.member_id && (
              <p className="text-xs text-rose-500">
                {assignForm.formState.errors.member_id.message}
              </p>
            )}
          </div>
          <div className="flex justify-end gap-2 pt-3 border-t border-border/60">
            <Button type="button" variant="outline" onClick={() => setAssigningLocker(null)}>
              Cancel
            </Button>
            <Button type="submit" disabled={assignMutation.isPending}>
              {assignMutation.isPending ? "Assigning..." : "Assign Locker"}
            </Button>
          </div>
        </form>
      </Dialog>

      <Dialog
        open={bulkOpen}
        onClose={() => setBulkOpen(false)}
        title="Bulk Add Lockers"
        description="Provision any exact number of lockers at once (10, 33, 59, 100, up to 500). Existing numbers are safely skipped."
      >
        <div className="space-y-4">
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="bulk-count">Number of Lockers (1–500)</Label>
              <Input
                id="bulk-count"
                type="number"
                min={1}
                max={500}
                value={bulkCount}
                onChange={(e) => setBulkCount(e.target.value)}
                placeholder="e.g. 33 or 100"
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="bulk-start">Starting Number</Label>
              <Input
                id="bulk-start"
                type="number"
                min={1}
                value={bulkStart}
                onChange={(e) => setBulkStart(e.target.value)}
              />
            </div>
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="bulk-prefix">Prefix (optional)</Label>
              <Input
                id="bulk-prefix"
                maxLength={10}
                value={bulkPrefix}
                onChange={(e) => setBulkPrefix(e.target.value)}
                placeholder="e.g. L- or IP-"
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="bulk-pad">Number Formatting</Label>
              <Select
                id="bulk-pad"
                value={bulkZeroPad}
                onChange={(e) => setBulkZeroPad(e.target.value)}
              >
                <option value="2">Zero-padded (01, 02...)</option>
                <option value="3">3-digit padded (001, 002...)</option>
                <option value="0">Plain numbers (1, 2...)</option>
              </Select>
            </div>
          </div>

          <div className="rounded-xl border border-border bg-muted/50 px-4 py-3 text-xs space-y-1">
            <p className="font-semibold text-foreground">Live Range Preview</p>
            <p className="font-mono text-muted-foreground">
              {safeCount} locker(s): <span className="text-foreground font-bold">{previewFirst}</span>{" "}
              &rarr; <span className="text-foreground font-bold">{previewLast}</span>
            </p>
          </div>

          <div className="flex justify-end gap-2 pt-3 border-t border-border/60">
            <Button type="button" variant="outline" onClick={() => setBulkOpen(false)}>
              Cancel
            </Button>
            <Button
              type="button"
              disabled={bulkMutation.isPending}
              onClick={() => bulkMutation.mutate()}
            >
              {bulkMutation.isPending ? "Creating..." : `Create ${safeCount} Locker(s)`}
            </Button>
          </div>
        </div>
      </Dialog>
    </AppShell>
  );
}
