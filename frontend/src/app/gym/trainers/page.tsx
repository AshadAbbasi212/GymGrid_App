"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Calendar, CheckCircle2, Dumbbell, Pencil, Plus, Search, Trash2, UserCog, Users, XCircle } from "lucide-react";
import { useState } from "react";
import { useForm } from "react-hook-form";
import { toast } from "sonner";
import { z } from "zod";
import { AppShell } from "@/components/app-shell";
import { Avatar } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Dialog } from "@/components/ui/dialog";
import { EmptyState } from "@/components/ui/empty-state";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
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
import { Textarea } from "@/components/ui/textarea";
import { ApiError, apiRequest } from "@/lib/api-client";
import type {
  BookingStatus,
  PaginatedResponse,
  TrainerBookingRead,
  TrainerRead,
} from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";
import { formatCurrency, formatDate } from "@/lib/utils";

const DAY_NAMES = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];

const createTrainerSchema = z.object({
  first_name: z.string().min(1, "First name required"),
  last_name: z.string().min(1, "Last name required"),
  username: z.string().min(3, "Username must be at least 3 characters"),
  email: z.string().email("Valid email required"),
  password: z.string().min(8, "Password must be at least 8 characters"),
  phone: z.string().max(20),
  specialty: z.string().min(2, "Specialty required").max(120),
  hourly_rate: z.number().min(0),
  experience_years: z.number().int().min(0),
  bio: z.string().max(1000),
  is_available_for_booking: z.boolean(),
});

const editTrainerSchema = z.object({
  first_name: z.string().min(1, "First name required"),
  last_name: z.string().min(1, "Last name required"),
  phone: z.string().max(20),
  specialty: z.string().min(2, "Specialty required").max(120),
  hourly_rate: z.number().min(0),
  experience_years: z.number().int().min(0),
  bio: z.string().max(1000),
  is_available_for_booking: z.boolean(),
});

type CreateTrainerValues = z.infer<typeof createTrainerSchema>;
type EditTrainerValues = z.infer<typeof editTrainerSchema>;

export default function GymTrainersPage() {
  const queryClient = useQueryClient();
  const [search, setSearch] = useState("");
  const debouncedSearch = useDebouncedValue(search, 250);
  const [page, setPage] = useState(1);
  const [createOpen, setCreateOpen] = useState(false);
  const [editing, setEditing] = useState<TrainerRead | null>(null);

  const trainersQuery = useQuery({
    queryKey: ["gym-trainers", debouncedSearch, page],
    queryFn: () =>
      apiRequest<PaginatedResponse<TrainerRead>>("/trainers", {
        params: { search: debouncedSearch || undefined, page, page_size: 12 },
      }),
  });

  const bookingsQuery = useQuery({
    queryKey: ["gym-trainer-bookings"],
    queryFn: () =>
      apiRequest<PaginatedResponse<TrainerBookingRead>>("/trainers/bookings", {
        params: { page: 1, page_size: 12 },
      }),
  });

  const createForm = useForm<CreateTrainerValues>({
    resolver: zodResolver(createTrainerSchema),
    defaultValues: {
      first_name: "",
      last_name: "",
      username: "",
      email: "",
      password: "",
      phone: "",
      specialty: "Strength & Conditioning",
      hourly_rate: 35,
      experience_years: 3,
      bio: "",
      is_available_for_booking: true,
    },
  });

  const editForm = useForm<EditTrainerValues>({
    resolver: zodResolver(editTrainerSchema),
  });

  const createMutation = useMutation({
    mutationFn: (values: CreateTrainerValues) =>
      apiRequest<TrainerRead>("/trainers", {
        method: "POST",
        body: JSON.stringify(values),
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-trainers"] });
      setCreateOpen(false);
      createForm.reset();
      toast.success("Trainer account created with default Mon–Fri availability.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to create trainer");
    },
  });

  const editMutation = useMutation({
    mutationFn: (values: EditTrainerValues) =>
      apiRequest<TrainerRead>(`/trainers/${editing?.id}`, {
        method: "PATCH",
        body: JSON.stringify(values),
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-trainers"] });
      setEditing(null);
      toast.success("Trainer updated.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to update trainer");
    },
  });

  const deleteMutation = useMutation({
    mutationFn: (trainerId: number) => apiRequest(`/trainers/${trainerId}`, { method: "DELETE" }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-trainers"] });
      toast.success("Trainer removed.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to delete trainer");
    },
  });

  const bookingStatusMutation = useMutation({
    mutationFn: ({ id, status }: { id: number; status: BookingStatus }) =>
      apiRequest<TrainerBookingRead>(`/trainers/bookings/${id}`, {
        method: "PATCH",
        body: JSON.stringify({ status }),
      }),
    onSuccess: (b) => {
      void queryClient.invalidateQueries({ queryKey: ["gym-trainer-bookings"] });
      toast.success(`Session marked ${b.status}.`);
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to update booking");
    },
  });

  const trainers = trainersQuery.data?.items ?? [];
  const bookings = bookingsQuery.data?.items ?? [];

  return (
    <AppShell
      title="Club Trainers & Coaching"
      subtitle="Add gym trainers, view availability schedules, and oversee member training bookings"
      actions={
        <Button size="sm" onClick={() => setCreateOpen(true)}>
          <Plus className="h-4 w-4" />
          Add Trainer
        </Button>
      }
    >
      <Card>
        <CardHeader className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 border-b border-border/60">
          <div>
            <CardTitle className="flex items-center gap-2 text-base">
              <UserCog className="h-4 w-4 text-muted-foreground" />
              Trainers Roster
            </CardTitle>
            <CardDescription>
              Trainers get their own /trainer portal and can be assigned directly on any member&apos;s profile
            </CardDescription>
          </div>
          <div className="relative w-full sm:w-64">
            <Search className="absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
            <Input
              placeholder="Search name or specialty..."
              className="pl-9"
              value={search}
              onChange={(e) => {
                setSearch(e.target.value);
                setPage(1);
              }}
            />
          </div>
        </CardHeader>
        <CardContent className="p-0">
          {trainersQuery.isLoading ? (
            <div className="p-6 space-y-3">
              {[...Array(3)].map((_, i) => (
                <Skeleton key={i} className="h-14 w-full rounded-xl" />
              ))}
            </div>
          ) : trainers.length === 0 ? (
            <EmptyState
              icon={<Dumbbell className="h-6 w-6" />}
              title="No trainers added yet"
              description="Create trainer accounts so members can book coaching sessions and staff can assign trainers."
              action={
                <Button size="sm" onClick={() => setCreateOpen(true)}>
                  <Plus className="h-4 w-4" />
                  Add First Trainer
                </Button>
              }
            />
          ) : (
            <>
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Trainer</TableHead>
                    <TableHead>Specialty</TableHead>
                    <TableHead>Rate &amp; Exp</TableHead>
                    <TableHead>Assigned</TableHead>
                    <TableHead>Availability</TableHead>
                    <TableHead>Status</TableHead>
                    <TableHead className="text-right">Actions</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {trainers.map((tr) => (
                    <TableRow key={tr.id}>
                      <TableCell>
                        <div className="flex items-center gap-3">
                          <Avatar name={tr.full_name} size="md" />
                          <div>
                            <p className="font-semibold text-foreground">{tr.full_name}</p>
                            <p className="text-xs text-muted-foreground">{tr.email}</p>
                          </div>
                        </div>
                      </TableCell>
                      <TableCell className="text-sm font-medium">{tr.specialty}</TableCell>
                      <TableCell className="text-xs tabular-nums">
                        <span className="font-semibold">
                          {formatCurrency(tr.hourly_rate, tr.gym_currency)}/hr
                        </span>
                        <span className="block text-muted-foreground">
                          {tr.experience_years} yrs exp
                        </span>
                      </TableCell>
                      <TableCell>
                        <Badge variant="secondary" className="inline-flex items-center gap-1">
                          <Users className="h-3 w-3" />
                          {tr.assigned_members_count}
                        </Badge>
                      </TableCell>
                      <TableCell className="text-xs text-muted-foreground max-w-xs">
                        {tr.availabilities.length === 0 ? (
                          "No slots"
                        ) : (
                          <div className="flex flex-wrap gap-1">
                            {tr.availabilities.slice(0, 4).map((slot) => (
                              <span
                                key={slot.id}
                                className="rounded bg-muted px-1.5 py-0.5 font-mono text-[10px]"
                              >
                                {DAY_NAMES[slot.day_of_week]} {slot.start_time}-{slot.end_time}
                              </span>
                            ))}
                            {tr.availabilities.length > 4 && (
                              <span className="text-[10px]">+{tr.availabilities.length - 4}</span>
                            )}
                          </div>
                        )}
                      </TableCell>
                      <TableCell>
                        <Badge dot variant={tr.is_available_for_booking ? "success" : "secondary"}>
                          {tr.is_available_for_booking ? "Bookable" : "Paused"}
                        </Badge>
                      </TableCell>
                      <TableCell className="text-right space-x-1 whitespace-nowrap">
                        <Button
                          variant="ghost"
                          size="icon"
                          aria-label={`Edit ${tr.full_name}`}
                          onClick={() => {
                            setEditing(tr);
                            editForm.reset({
                              first_name: tr.first_name,
                              last_name: tr.last_name,
                              phone: tr.phone,
                              specialty: tr.specialty,
                              hourly_rate: Number.parseFloat(tr.hourly_rate) || 0,
                              experience_years: tr.experience_years,
                              bio: tr.bio || "",
                              is_available_for_booking: tr.is_available_for_booking,
                            });
                          }}
                        >
                          <Pencil className="h-4 w-4" />
                        </Button>
                        <Button
                          variant="ghost"
                          size="icon"
                          aria-label={`Delete ${tr.full_name}`}
                          onClick={() => {
                            if (window.confirm(`Remove trainer ${tr.full_name}?`)) {
                              deleteMutation.mutate(tr.id);
                            }
                          }}
                        >
                          <Trash2 className="h-4 w-4 text-rose-500" />
                        </Button>
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
              {trainersQuery.data && (
                <Pagination
                  page={trainersQuery.data.page}
                  totalPages={trainersQuery.data.total_pages}
                  total={trainersQuery.data.total}
                  onPageChange={setPage}
                />
              )}
            </>
          )}
        </CardContent>
      </Card>

      {/* Facility Bookings Ledger */}
      <Card>
        <CardHeader className="border-b border-border/60">
          <CardTitle className="flex items-center gap-2 text-base">
            <Calendar className="h-4 w-4 text-muted-foreground" />
            Recent Trainer Session Bookings
          </CardTitle>
          <CardDescription>Live overview of athlete bookings across all club trainers</CardDescription>
        </CardHeader>
        <CardContent className="p-0">
          {bookings.length === 0 ? (
            <div className="p-6">
              <EmptyState
                icon={Calendar}
                title="No training bookings yet"
                description="Bookings requested by members will appear here and in the trainer's /trainer portal."
              />
            </div>
          ) : (
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Date &amp; Time</TableHead>
                  <TableHead>Member</TableHead>
                  <TableHead>Trainer</TableHead>
                  <TableHead>Status</TableHead>
                  <TableHead className="text-right">Actions</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {bookings.map((b) => (
                  <TableRow key={b.id}>
                    <TableCell className="tabular-nums text-xs">
                      <p className="font-semibold">{formatDate(b.session_date)}</p>
                      <p className="text-muted-foreground">
                        {b.start_time} ({b.duration_minutes}m)
                      </p>
                    </TableCell>
                    <TableCell className="font-medium">{b.member_name}</TableCell>
                    <TableCell>
                      <p className="font-medium">{b.trainer_name}</p>
                      <p className="text-xs text-muted-foreground">{b.trainer_specialty}</p>
                    </TableCell>
                    <TableCell>
                      <Badge
                        dot
                        variant={
                          b.status === "confirmed" || b.status === "completed"
                            ? "success"
                            : b.status === "pending"
                              ? "warning"
                              : "destructive"
                        }
                      >
                        {b.status}
                      </Badge>
                    </TableCell>
                    <TableCell className="text-right space-x-1 whitespace-nowrap">
                      {b.status === "pending" && (
                        <Button
                          size="sm"
                          variant="outline"
                          onClick={() =>
                            bookingStatusMutation.mutate({ id: b.id, status: "confirmed" })
                          }
                        >
                          <CheckCircle2 className="h-3.5 w-3.5 text-emerald-600" />
                          Confirm
                        </Button>
                      )}
                      {(b.status === "pending" || b.status === "confirmed") && (
                        <Button
                          size="sm"
                          variant="ghost"
                          onClick={() =>
                            bookingStatusMutation.mutate({ id: b.id, status: "cancelled" })
                          }
                        >
                          <XCircle className="h-3.5 w-3.5 text-rose-500" />
                          Cancel
                        </Button>
                      )}
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          )}
        </CardContent>
      </Card>

      {/* Add Trainer Dialog */}
      <Dialog
        open={createOpen}
        onClose={() => setCreateOpen(false)}
        title="Add Club Trainer"
        description="Creates a login for the /trainer panel with default Mon–Fri availability."
        className="max-w-xl"
      >
        <form
          onSubmit={createForm.handleSubmit((v) => createMutation.mutate(v))}
          className="space-y-3.5 max-h-[75vh] overflow-y-auto pr-1"
        >
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="tr-first">First Name</Label>
              <Input id="tr-first" {...createForm.register("first_name")} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="tr-last">Last Name</Label>
              <Input id="tr-last" {...createForm.register("last_name")} />
            </div>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="tr-user">Username</Label>
              <Input id="tr-user" {...createForm.register("username")} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="tr-email">Email</Label>
              <Input id="tr-email" type="email" {...createForm.register("email")} />
            </div>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="tr-pass">Password (min 8 chars)</Label>
              <Input id="tr-pass" type="password" {...createForm.register("password")} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="tr-phone">Phone</Label>
              <Input id="tr-phone" {...createForm.register("phone")} />
            </div>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <div className="space-y-1.5 sm:col-span-1">
              <Label htmlFor="tr-spec">Specialty</Label>
              <Input id="tr-spec" {...createForm.register("specialty")} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="tr-rate">Hourly Rate</Label>
              <Input
                id="tr-rate"
                type="number"
                step="0.01"
                min={0}
                {...createForm.register("hourly_rate", { valueAsNumber: true })}
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="tr-exp">Experience (yrs)</Label>
              <Input
                id="tr-exp"
                type="number"
                min={0}
                {...createForm.register("experience_years", { valueAsNumber: true })}
              />
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="tr-bio">Bio (optional)</Label>
            <Textarea id="tr-bio" rows={2} {...createForm.register("bio")} />
          </div>
          <div className="flex justify-end gap-2 pt-3 border-t border-border">
            <Button type="button" variant="outline" onClick={() => setCreateOpen(false)}>
              Cancel
            </Button>
            <Button type="submit" disabled={createMutation.isPending}>
              {createMutation.isPending ? "Creating..." : "Create Trainer"}
            </Button>
          </div>
        </form>
      </Dialog>

      {/* Edit Trainer Dialog */}
      <Dialog
        open={Boolean(editing)}
        onClose={() => setEditing(null)}
        title={`Edit Trainer — ${editing?.full_name ?? ""}`}
      >
        <form
          onSubmit={editForm.handleSubmit((v) => editMutation.mutate(v))}
          className="space-y-3.5"
        >
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label>First Name</Label>
              <Input {...editForm.register("first_name")} />
            </div>
            <div className="space-y-1.5">
              <Label>Last Name</Label>
              <Input {...editForm.register("last_name")} />
            </div>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <div className="space-y-1.5">
              <Label>Specialty</Label>
              <Input {...editForm.register("specialty")} />
            </div>
            <div className="space-y-1.5">
              <Label>Hourly Rate</Label>
              <Input
                type="number"
                step="0.01"
                min={0}
                {...editForm.register("hourly_rate", { valueAsNumber: true })}
              />
            </div>
            <div className="space-y-1.5">
              <Label>Experience (yrs)</Label>
              <Input
                type="number"
                min={0}
                {...editForm.register("experience_years", { valueAsNumber: true })}
              />
            </div>
          </div>
          <div className="space-y-1.5">
            <Label>Bio</Label>
            <Textarea rows={2} {...editForm.register("bio")} />
          </div>
          <label className="flex items-center gap-2 text-sm font-medium cursor-pointer">
            <input
              type="checkbox"
              className="h-4 w-4 rounded border-border accent-primary"
              {...editForm.register("is_available_for_booking")}
            />
            Available for member session booking
          </label>
          <div className="flex justify-end gap-2 pt-3 border-t border-border">
            <Button type="button" variant="outline" onClick={() => setEditing(null)}>
              Cancel
            </Button>
            <Button type="submit" disabled={editMutation.isPending}>
              Save Changes
            </Button>
          </div>
        </form>
      </Dialog>
    </AppShell>
  );
}
