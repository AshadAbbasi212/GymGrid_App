"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  CalendarClock,
  Dumbbell,
  LayoutGrid,
  List,
  Pencil,
  Plus,
  Search,
  Trash2,
} from "lucide-react";
import { useState } from "react";
import { useForm } from "react-hook-form";
import { toast } from "sonner";
import { z } from "zod";
import { AppShell } from "@/components/app-shell";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardFooter,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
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
import { Textarea } from "@/components/ui/textarea";
import { ApiError, apiRequest } from "@/lib/api-client";
import type { MembershipPlanRead, PaginatedResponse } from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";
import { cn, formatCurrency } from "@/lib/utils";

const planSchema = z.object({
  name: z.string().min(2, "Plan name is required"),
  price: z.coerce.number().min(0, "Price must be zero or positive"),
  duration_in_days: z.coerce.number().int().min(1, "Duration must be at least 1 day"),
  description: z.string().max(1000),
  is_active: z.boolean(),
});

type PlanValues = z.infer<typeof planSchema>;

export default function GymPlansPage() {
  const queryClient = useQueryClient();
  const [search, setSearch] = useState("");
  const debouncedSearch = useDebouncedValue(search, 250);
  const [activeFilter, setActiveFilter] = useState("");
  const [viewMode, setViewMode] = useState<"grid" | "table">("grid");
  const [page, setPage] = useState(1);
  const [dialogOpen, setDialogOpen] = useState(false);
  const [editing, setEditing] = useState<MembershipPlanRead | null>(null);

  const plansQuery = useQuery({
    queryKey: ["gym-plans", debouncedSearch, activeFilter, page],
    queryFn: () =>
      apiRequest<PaginatedResponse<MembershipPlanRead>>("/plans", {
        params: {
          search: debouncedSearch,
          is_active: activeFilter === "" ? undefined : activeFilter === "true",
          page,
          page_size: 12,
        },
      }),
  });

  const {
    register,
    handleSubmit,
    reset,
    formState: { errors },
  } = useForm({
    resolver: zodResolver(planSchema),
    defaultValues: {
      name: "",
      price: 49.99,
      duration_in_days: 30,
      description: "",
      is_active: true,
    },
  });

  const openCreate = () => {
    setEditing(null);
    reset({ name: "", price: 49.99, duration_in_days: 30, description: "", is_active: true });
    setDialogOpen(true);
  };

  const openEdit = (plan: MembershipPlanRead) => {
    setEditing(plan);
    reset({
      name: plan.name,
      price: Number(plan.price),
      duration_in_days: plan.duration_in_days,
      description: plan.description || "",
      is_active: plan.is_active,
    });
    setDialogOpen(true);
  };

  const saveMutation = useMutation({
    mutationFn: (values: PlanValues) =>
      editing
        ? apiRequest<MembershipPlanRead>(`/plans/${editing.id}`, {
            method: "PATCH",
            body: JSON.stringify(values),
          })
        : apiRequest<MembershipPlanRead>("/plans", {
            method: "POST",
            body: JSON.stringify(values),
          }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-plans"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-plans-all"] });
      setDialogOpen(false);
      toast.success(editing ? "Plan updated." : "Plan created.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to save plan");
    },
  });

  const deleteMutation = useMutation({
    mutationFn: (id: number) => apiRequest(`/plans/${id}`, { method: "DELETE" }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-plans"] });
      toast.success("Plan deleted.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to delete plan");
    },
  });

  const plans = plansQuery.data?.items ?? [];

  return (
    <AppShell
      title="Membership Plans"
      subtitle="Design pricing tiers, duration terms, and member-facing packages"
      actions={
        <Button size="sm" onClick={openCreate}>
          <Plus className="h-4 w-4" />
          Add Plan
        </Button>
      }
    >
      {/* Controls Bar */}
      <Card>
        <CardContent className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 py-4">
          <div className="flex flex-col sm:flex-row gap-3 flex-1">
            <div className="relative sm:w-72">
              <Search className="absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
              <Input
                id="plans-search"
                name="search"
                aria-label="Search plans"
                placeholder="Search plans..."
                className="pl-9"
                value={search}
                onChange={(e) => {
                  setSearch(e.target.value);
                  setPage(1);
                }}
              />
            </div>
            <Select
              id="plans-status-filter"
              name="status_filter"
              aria-label="Filter plans by active status"
              value={activeFilter}
              onChange={(e) => {
                setActiveFilter(e.target.value);
                setPage(1);
              }}
              className="sm:w-40"
            >
              <option value="">All Plans</option>
              <option value="true">Active Only</option>
              <option value="false">Inactive</option>
            </Select>
          </div>
          <div className="inline-flex rounded-xl bg-muted/80 p-1 border border-border/60 self-start sm:self-auto">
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
              Cards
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

      {plansQuery.isLoading ? (
        <div className="grid grid-cols-1 gap-5 md:grid-cols-2 lg:grid-cols-3">
          {[...Array(3)].map((_, i) => (
            <Skeleton key={i} className="h-52 w-full rounded-2xl" />
          ))}
        </div>
      ) : plans.length === 0 ? (
        <Card>
          <EmptyState
            icon={<Dumbbell className="h-6 w-6" />}
            title="No membership plans found"
            description={
              debouncedSearch || activeFilter
                ? "Try clearing your search or status filter."
                : "Create your first plan so members can subscribe and enroll."
            }
            action={
              !debouncedSearch && !activeFilter ? (
                <Button size="sm" onClick={openCreate}>
                  <Plus className="h-4 w-4" />
                  Create First Plan
                </Button>
              ) : undefined
            }
          />
        </Card>
      ) : viewMode === "grid" ? (
        <div className="grid grid-cols-1 gap-5 md:grid-cols-2 lg:grid-cols-3">
          {plans.map((plan) => {
            const dailyRate =
              plan.duration_in_days > 0 ? Number(plan.price) / plan.duration_in_days : 0;
            return (
              <Card
                key={plan.id}
                className={cn(
                  "flex flex-col justify-between transition-all hover:shadow-md",
                  !plan.is_active && "opacity-75"
                )}
              >
                <CardHeader className="pb-3">
                  <div className="flex items-start justify-between gap-2">
                    <div>
                      <CardTitle className="text-lg">{plan.name}</CardTitle>
                      <CardDescription className="mt-1 inline-flex items-center gap-1.5">
                        <CalendarClock className="h-3.5 w-3.5" />
                        {plan.duration_in_days} days term
                      </CardDescription>
                    </div>
                    <Badge variant={plan.is_active ? "success" : "secondary"} dot>
                      {plan.is_active ? "Active" : "Inactive"}
                    </Badge>
                  </div>
                </CardHeader>
                <CardContent className="space-y-3">
                  <div className="flex items-baseline gap-2">
                    <span className="font-display text-3xl font-bold tracking-tight tabular-nums">
                      {formatCurrency(plan.price, plan.gym_currency)}
                    </span>
                    <span className="text-xs font-medium text-muted-foreground tabular-nums">
                      ({formatCurrency(dailyRate, plan.gym_currency)} / day)
                    </span>
                  </div>
                  <p className="text-sm text-muted-foreground leading-relaxed line-clamp-3">
                    {plan.description || "Standard facility access included during active term."}
                  </p>
                </CardContent>
                <CardFooter className="border-t border-border/60 pt-3 flex items-center justify-end gap-2">
                  <Button
                    variant="outline"
                    size="sm"
                    aria-label={`Edit ${plan.name}`}
                    onClick={() => openEdit(plan)}
                  >
                    <Pencil className="h-3.5 w-3.5" />
                    Edit
                  </Button>
                  <Button
                    variant="ghost"
                    size="sm"
                    aria-label={`Delete ${plan.name}`}
                    onClick={() => {
                      if (window.confirm(`Delete plan "${plan.name}"?`)) {
                        deleteMutation.mutate(plan.id);
                      }
                    }}
                  >
                    <Trash2 className="h-3.5 w-3.5 text-rose-500" />
                    Delete
                  </Button>
                </CardFooter>
              </Card>
            );
          })}
        </div>
      ) : (
        <Card>
          <CardContent className="p-0">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Plan Name</TableHead>
                  <TableHead>Duration</TableHead>
                  <TableHead>Price</TableHead>
                  <TableHead>Daily Rate</TableHead>
                  <TableHead>Description</TableHead>
                  <TableHead>Status</TableHead>
                  <TableHead className="text-right">Actions</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {plans.map((plan) => {
                  const dailyRate =
                    plan.duration_in_days > 0 ? Number(plan.price) / plan.duration_in_days : 0;
                  return (
                    <TableRow key={plan.id}>
                      <TableCell className="font-semibold">{plan.name}</TableCell>
                      <TableCell className="tabular-nums">{plan.duration_in_days} days</TableCell>
                      <TableCell className="font-semibold tabular-nums">
                        {formatCurrency(plan.price, plan.gym_currency)}
                      </TableCell>
                      <TableCell className="text-xs text-muted-foreground tabular-nums">
                        {formatCurrency(dailyRate, plan.gym_currency)}/day
                      </TableCell>
                      <TableCell className="max-w-xs truncate text-muted-foreground">
                        {plan.description || "—"}
                      </TableCell>
                      <TableCell>
                        <Badge variant={plan.is_active ? "success" : "secondary"} dot>
                          {plan.is_active ? "Active" : "Inactive"}
                        </Badge>
                      </TableCell>
                      <TableCell className="text-right space-x-1">
                        <Button
                          variant="ghost"
                          size="icon"
                          aria-label={`Edit ${plan.name}`}
                          onClick={() => openEdit(plan)}
                        >
                          <Pencil className="h-4 w-4" />
                        </Button>
                        <Button
                          variant="ghost"
                          size="icon"
                          aria-label={`Delete ${plan.name}`}
                          onClick={() => {
                            if (window.confirm(`Delete plan "${plan.name}"?`)) {
                              deleteMutation.mutate(plan.id);
                            }
                          }}
                        >
                          <Trash2 className="h-4 w-4 text-rose-500" />
                        </Button>
                      </TableCell>
                    </TableRow>
                  );
                })}
              </TableBody>
            </Table>
          </CardContent>
        </Card>
      )}

      {plansQuery.data && plans.length > 0 && (
        <Pagination
          page={plansQuery.data.page}
          totalPages={plansQuery.data.total_pages}
          total={plansQuery.data.total}
          onPageChange={setPage}
        />
      )}

      <Dialog
        open={dialogOpen}
        onClose={() => setDialogOpen(false)}
        title={editing ? "Edit Membership Plan" : "Create Membership Plan"}
        description="Set pricing, billing cycle duration, and directory availability."
      >
        <form onSubmit={handleSubmit((vals) => saveMutation.mutate(vals))} className="space-y-4">
          <div className="space-y-1.5">
            <Label htmlFor="plan-name">Plan Name</Label>
            <Input id="plan-name" placeholder="e.g. Monthly Pro" {...register("name")} />
            {errors.name && <p className="text-xs text-rose-500">{errors.name.message}</p>}
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="plan-price">Price ($)</Label>
              <Input id="plan-price" type="number" step="0.01" {...register("price")} />
              {errors.price && <p className="text-xs text-rose-500">{errors.price.message}</p>}
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="plan-duration">Duration (Days)</Label>
              <Input id="plan-duration" type="number" {...register("duration_in_days")} />
              {errors.duration_in_days && (
                <p className="text-xs text-rose-500">{errors.duration_in_days.message}</p>
              )}
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="plan-description">Description</Label>
            <Textarea
              id="plan-description"
              placeholder="Included perks, classes, or trainer sessions..."
              rows={3}
              {...register("description")}
            />
          </div>
          <label className="flex items-center gap-2.5 text-sm font-medium cursor-pointer select-none">
            <input
              type="checkbox"
              className="h-4 w-4 rounded border-border accent-primary"
              {...register("is_active")}
            />
            <span>Available for member enrollment</span>
          </label>
          <div className="flex justify-end gap-2 pt-3 border-t border-border/60">
            <Button type="button" variant="outline" onClick={() => setDialogOpen(false)}>
              Cancel
            </Button>
            <Button type="submit" disabled={saveMutation.isPending}>
              {saveMutation.isPending ? "Saving..." : editing ? "Save Changes" : "Create Plan"}
            </Button>
          </div>
        </form>
      </Dialog>
    </AppShell>
  );
}
