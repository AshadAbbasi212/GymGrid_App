"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  Activity,
  Calendar,
  CheckCircle2,
  Clock,
  Dumbbell,
  Eye,
  Plus,
  Trash2,
  Users,
  XCircle,
} from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import { AppShell } from "@/components/app-shell";
import { Avatar } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Dialog } from "@/components/ui/dialog";
import { EmptyState } from "@/components/ui/empty-state";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { Skeleton } from "@/components/ui/skeleton";
import { MetricStrip, StatCard } from "@/components/ui/stat-card";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { ApiError, apiRequest } from "@/lib/api-client";
import type {
  BookingStatus,
  MemberRead,
  PaginatedResponse,
  TrainerBookingRead,
  TrainerMemberProgressRead,
  TrainerPortalRead,
} from "@/lib/types";
import { formatDate } from "@/lib/utils";

const DAY_NAMES = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"];

export default function TrainerPortalPage() {
  const queryClient = useQueryClient();
  const [slotOpen, setSlotOpen] = useState(false);
  const [dayOfWeek, setDayOfWeek] = useState("0");
  const [startTime, setStartTime] = useState("09:00");
  const [endTime, setEndTime] = useState("13:00");
  const [noteByBookingId, setNoteByBookingId] = useState<Record<number, string>>({});
  const [inspectMemberId, setInspectMemberId] = useState<number | null>(null);

  const portalQuery = useQuery({
    queryKey: ["trainer-me"],
    queryFn: () => apiRequest<TrainerPortalRead>("/trainers/me"),
  });

  const bookingsQuery = useQuery({
    queryKey: ["trainer-my-bookings"],
    queryFn: () =>
      apiRequest<PaginatedResponse<TrainerBookingRead>>("/trainers/bookings", {
        params: { page: 1, page_size: 25 },
      }),
  });

  const membersQuery = useQuery({
    queryKey: ["trainer-assigned-members"],
    queryFn: () =>
      apiRequest<PaginatedResponse<MemberRead>>("/trainers/members", {
        params: { page: 1, page_size: 25 },
      }),
  });

  const progressQuery = useQuery({
    queryKey: ["trainer-member-progress", inspectMemberId],
    queryFn: () =>
      apiRequest<TrainerMemberProgressRead>(`/trainers/members/${inspectMemberId}/progress`),
    enabled: inspectMemberId !== null,
  });

  const toggleBookingOpenMutation = useMutation({
    mutationFn: (nextVal: boolean) => {
      if (!portalQuery.data) throw new Error("Missing profile");
      return apiRequest(`/trainers/${portalQuery.data.trainer.id}`, {
        method: "PATCH",
        body: JSON.stringify({ is_available_for_booking: nextVal }),
      });
    },
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["trainer-me"] });
      toast.success("Booking availability updated.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to update availability");
    },
  });

  const addSlotMutation = useMutation({
    mutationFn: () => {
      if (!portalQuery.data) throw new Error("Missing profile");
      return apiRequest(`/trainers/${portalQuery.data.trainer.id}/availability`, {
        method: "POST",
        body: JSON.stringify({
          day_of_week: Number(dayOfWeek),
          start_time: startTime,
          end_time: endTime,
          is_active: true,
        }),
      });
    },
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["trainer-me"] });
      setSlotOpen(false);
      toast.success("Availability window added.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to add availability");
    },
  });

  const deleteSlotMutation = useMutation({
    mutationFn: (slotId: number) =>
      apiRequest(`/trainers/availability/${slotId}`, { method: "DELETE" }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["trainer-me"] });
      toast.success("Availability slot removed.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to delete slot");
    },
  });

  const updateBookingMutation = useMutation({
    mutationFn: ({ id, status }: { id: number; status: BookingStatus }) =>
      apiRequest<TrainerBookingRead>(`/trainers/bookings/${id}`, {
        method: "PATCH",
        body: JSON.stringify({
          status,
          trainer_notes: noteByBookingId[id] || undefined,
        }),
      }),
    onSuccess: (updated) => {
      void queryClient.invalidateQueries({ queryKey: ["trainer-my-bookings"] });
      void queryClient.invalidateQueries({ queryKey: ["trainer-me"] });
      void queryClient.invalidateQueries({ queryKey: ["notifications"] });
      toast.success(`Session #${updated.id} marked as ${updated.status}.`);
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to update booking");
    },
  });

  const portal = portalQuery.data;
  const trainer = portal?.trainer;
  const bookings = bookingsQuery.data?.items ?? [];
  const assignedMembers = membersQuery.data?.items ?? [];
  const progress = progressQuery.data;

  return (
    <AppShell
      title={trainer ? `Coach ${trainer.full_name}` : "Trainer Portal"}
      subtitle={
        trainer
          ? `${trainer.gym_name} · ${trainer.specialty}`
          : "Manage coaching availability, member bookings, and athlete progress"
      }
      actions={
        trainer && (
          <div className="flex flex-wrap gap-2">
            <Button
              variant={trainer.is_available_for_booking ? "outline" : "default"}
              size="sm"
              onClick={() => toggleBookingOpenMutation.mutate(!trainer.is_available_for_booking)}
              disabled={toggleBookingOpenMutation.isPending}
            >
              {trainer.is_available_for_booking ? "Pause New Bookings" : "Accept Bookings"}
            </Button>
            <Button size="sm" onClick={() => setSlotOpen(true)}>
              <Plus className="h-4 w-4" />
              Add Time Slot
            </Button>
          </div>
        )
      }
    >
      <MetricStrip>
        <StatCard
          label="Assigned Athletes"
          value={portal?.assigned_members_count ?? "—"}
          subtext="Members coached directly"
          icon={<Users className="h-4 w-4" />}
          accent="indigo"
        />
        <StatCard
          label="Pending Requests"
          value={portal?.pending_bookings_count ?? "—"}
          subtext="Awaiting your confirmation"
          icon={<Clock className="h-4 w-4" />}
          accent="amber"
        />
        <StatCard
          label="Confirmed Sessions"
          value={portal?.confirmed_bookings_count ?? "—"}
          subtext="Scheduled on calendar"
          icon={<Calendar className="h-4 w-4" />}
          accent="emerald"
        />
        <StatCard
          label="Weekly Slots"
          value={trainer?.availabilities.length ?? "—"}
          subtext={trainer?.is_available_for_booking ? "Bookable by members" : "Bookings paused"}
          icon={<Dumbbell className="h-4 w-4" />}
          accent="sky"
        />
      </MetricStrip>

      {/* Session Bookings */}
      <Card>
        <CardHeader className="border-b border-border/60">
          <CardTitle className="flex items-center gap-2 text-base">
            <Calendar className="h-4 w-4 text-muted-foreground" />
            Member Booking Requests &amp; Sessions
          </CardTitle>
          <CardDescription>
            Confirm, complete, or leave session instructions for booked gym members
          </CardDescription>
        </CardHeader>
        <CardContent className="p-0">
          {bookingsQuery.isLoading ? (
            <div className="p-6 space-y-3">
              {[...Array(3)].map((_, i) => (
                <Skeleton key={i} className="h-14 w-full rounded-xl" />
              ))}
            </div>
          ) : bookings.length === 0 ? (
            <EmptyState
              icon={<Calendar className="h-6 w-6" />}
              title="No sessions booked yet"
              description="Members at your gym will see your availability and can book sessions here."
            />
          ) : (
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Date &amp; Time</TableHead>
                  <TableHead>Member</TableHead>
                  <TableHead>Goal / Notes</TableHead>
                  <TableHead>Coach Reply</TableHead>
                  <TableHead>Status</TableHead>
                  <TableHead className="text-right">Actions</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {bookings.map((b) => (
                  <TableRow key={b.id}>
                    <TableCell className="tabular-nums whitespace-nowrap">
                      <p className="font-semibold">{formatDate(b.session_date)}</p>
                      <p className="text-xs text-muted-foreground">
                        {b.start_time} · {b.duration_minutes}m
                      </p>
                    </TableCell>
                    <TableCell>
                      <p className="font-semibold">{b.member_name}</p>
                      <p className="text-xs text-muted-foreground">{b.member_email}</p>
                    </TableCell>
                    <TableCell className="text-xs text-muted-foreground max-w-xs">
                      {b.goal_notes || "General session"}
                    </TableCell>
                    <TableCell className="min-w-44">
                      {b.status === "pending" || b.status === "confirmed" ? (
                        <Input
                          placeholder="Add coach note..."
                          className="h-8 text-xs"
                          value={noteByBookingId[b.id] ?? b.trainer_notes ?? ""}
                          onChange={(e) =>
                            setNoteByBookingId((prev) => ({ ...prev, [b.id]: e.target.value }))
                          }
                        />
                      ) : (
                        <span className="text-xs text-muted-foreground">
                          {b.trainer_notes || "—"}
                        </span>
                      )}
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
                          onClick={() =>
                            updateBookingMutation.mutate({ id: b.id, status: "confirmed" })
                          }
                          disabled={updateBookingMutation.isPending}
                        >
                          <CheckCircle2 className="h-3.5 w-3.5" />
                          Confirm
                        </Button>
                      )}
                      {b.status === "confirmed" && (
                        <Button
                          size="sm"
                          variant="outline"
                          onClick={() =>
                            updateBookingMutation.mutate({ id: b.id, status: "completed" })
                          }
                          disabled={updateBookingMutation.isPending}
                        >
                          Complete
                        </Button>
                      )}
                      {(b.status === "pending" || b.status === "confirmed") && (
                        <Button
                          size="sm"
                          variant="ghost"
                          onClick={() =>
                            updateBookingMutation.mutate({ id: b.id, status: "cancelled" })
                          }
                          disabled={updateBookingMutation.isPending}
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

      <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
        {/* Weekly Availability Schedule */}
        <Card>
          <CardHeader className="flex flex-row items-center justify-between border-b border-border/60">
            <div>
              <CardTitle className="text-base">Weekly Availability Windows</CardTitle>
              <CardDescription>Slots visible to gym members for booking</CardDescription>
            </div>
            <Button size="sm" variant="outline" onClick={() => setSlotOpen(true)}>
              <Plus className="h-3.5 w-3.5" />
              Add Slot
            </Button>
          </CardHeader>
          <CardContent className="pt-5">
            {!trainer || trainer.availabilities.length === 0 ? (
              <p className="text-sm text-muted-foreground">
                No availability slots added yet. Add weekly hours so members know when to book.
              </p>
            ) : (
              <div className="space-y-2.5">
                {trainer.availabilities.map((slot) => (
                  <div
                    key={slot.id}
                    className="flex items-center justify-between rounded-xl border border-border px-4 py-2.5 text-sm"
                  >
                    <div className="flex items-center gap-3">
                      <Badge variant="secondary" className="w-24 justify-center">
                        {DAY_NAMES[slot.day_of_week]}
                      </Badge>
                      <span className="font-mono font-medium">
                        {slot.start_time} &rarr; {slot.end_time}
                      </span>
                    </div>
                    <Button
                      variant="ghost"
                      size="icon"
                      aria-label="Remove availability slot"
                      onClick={() => deleteSlotMutation.mutate(slot.id)}
                    >
                      <Trash2 className="h-4 w-4 text-rose-500" />
                    </Button>
                  </div>
                ))}
              </div>
            )}
          </CardContent>
        </Card>

        {/* Assigned Athletes + Progress Inspection */}
        <Card>
          <CardHeader className="border-b border-border/60">
            <CardTitle className="flex items-center gap-2 text-base">
              <Activity className="h-4 w-4 text-muted-foreground" />
              Assigned Athletes &amp; Progress
            </CardTitle>
            <CardDescription>
              Inspect athlete weight, height, BMI, fitness goals, and logged daily workouts
            </CardDescription>
          </CardHeader>
          <CardContent className="p-0">
            {assignedMembers.length === 0 ? (
              <div className="p-6">
                <EmptyState
                  icon={Users}
                  title="No assigned athletes yet"
                  description="Gym administrators can assign members directly to your roster."
                />
              </div>
            ) : (
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Athlete</TableHead>
                    <TableHead>Plan</TableHead>
                    <TableHead className="text-right">Progress</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {assignedMembers.map((m) => (
                    <TableRow key={m.id}>
                      <TableCell>
                        <div className="flex items-center gap-2.5">
                          <Avatar name={m.full_name} size="sm" />
                          <div>
                            <p className="font-semibold text-sm">{m.full_name}</p>
                            <p className="text-xs text-muted-foreground">{m.email}</p>
                          </div>
                        </div>
                      </TableCell>
                      <TableCell className="text-xs text-muted-foreground">
                        {m.membership_plan_name || "No plan"}
                      </TableCell>
                      <TableCell className="text-right">
                        <Button
                          size="sm"
                          variant="outline"
                          onClick={() => setInspectMemberId(m.id)}
                        >
                          <Eye className="h-3.5 w-3.5" />
                          View Progress
                        </Button>
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            )}
          </CardContent>
        </Card>
      </div>

      {/* Add Availability Dialog */}
      <Dialog
        open={slotOpen}
        onClose={() => setSlotOpen(false)}
        title="Add Weekly Availability Window"
        description="Members can only book sessions inside your active availability hours."
      >
        <div className="space-y-4">
          <div className="space-y-1.5">
            <Label htmlFor="slot-day">Day of Week</Label>
            <Select id="slot-day" value={dayOfWeek} onChange={(e) => setDayOfWeek(e.target.value)}>
              {DAY_NAMES.map((name, idx) => (
                <option key={name} value={idx}>
                  {name}
                </option>
              ))}
            </Select>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="slot-start">Start Time</Label>
              <Input
                id="slot-start"
                type="time"
                value={startTime}
                onChange={(e) => setStartTime(e.target.value)}
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="slot-end">End Time</Label>
              <Input
                id="slot-end"
                type="time"
                value={endTime}
                onChange={(e) => setEndTime(e.target.value)}
              />
            </div>
          </div>
          <div className="flex justify-end gap-2 pt-3 border-t border-border">
            <Button type="button" variant="outline" onClick={() => setSlotOpen(false)}>
              Cancel
            </Button>
            <Button
              type="button"
              disabled={addSlotMutation.isPending}
              onClick={() => addSlotMutation.mutate()}
            >
              {addSlotMutation.isPending ? "Saving..." : "Save Time Slot"}
            </Button>
          </div>
        </div>
      </Dialog>

      {/* Athlete Progress Modal */}
      <Dialog
        open={inspectMemberId !== null}
        onClose={() => setInspectMemberId(null)}
        title={progress ? `${progress.member_name} — Athlete Progress` : "Loading Athlete Progress..."}
        className="max-w-2xl"
      >
        {progressQuery.isLoading || !progress ? (
          <div className="space-y-3 py-4">
            <Skeleton className="h-20 w-full rounded-xl" />
            <Skeleton className="h-32 w-full rounded-xl" />
          </div>
        ) : (
          <div className="space-y-4 max-h-[75vh] overflow-y-auto pr-1">
            {progress.body_profile ? (
              <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 rounded-xl border border-border bg-muted/40 p-4 text-sm">
                <div>
                  <span className="text-xs text-muted-foreground">Weight / Height</span>
                  <p className="font-bold tabular-nums">
                    {progress.body_profile.weight_kg} kg · {progress.body_profile.height_cm} cm
                  </p>
                </div>
                <div>
                  <span className="text-xs text-muted-foreground">BMI</span>
                  <p className="font-bold tabular-nums">
                    {progress.body_profile.bmi} ({progress.body_profile.bmi_category})
                  </p>
                </div>
                <div>
                  <span className="text-xs text-muted-foreground">Fitness Goal</span>
                  <p className="font-semibold capitalize">
                    {progress.body_profile.fitness_goal.replace("_", " ")}
                  </p>
                </div>
                <div>
                  <span className="text-xs text-muted-foreground">Streak / Week</span>
                  <p className="font-bold tabular-nums">
                    {progress.stats.current_streak_days}d streak · {progress.stats.workouts_this_week}/wk
                  </p>
                </div>
              </div>
            ) : (
              <p className="text-sm text-muted-foreground rounded-xl border border-border p-4">
                This athlete has not logged body metrics yet.
              </p>
            )}

            <div className="space-y-2">
              <p className="text-xs font-semibold uppercase tracking-wider text-muted-foreground">
                Recent Logged Workouts
              </p>
              {progress.recent_workouts.length === 0 ? (
                <p className="text-sm text-muted-foreground">No workout sessions logged yet.</p>
              ) : (
                <div className="space-y-2">
                  {progress.recent_workouts.map((w) => (
                    <div key={w.id} className="rounded-xl border border-border p-3 text-xs space-y-1">
                      <div className="flex items-center justify-between">
                        <span className="font-semibold text-sm text-foreground">{w.workout_type}</span>
                        <span className="text-muted-foreground tabular-nums">
                          {formatDate(w.workout_date)} · {w.duration_minutes}m
                        </span>
                      </div>
                      <p className="text-muted-foreground">{w.muscle_groups}</p>
                      <p className="text-foreground">{w.exercises_summary}</p>
                    </div>
                  ))}
                </div>
              )}
            </div>
          </div>
        )}
      </Dialog>
    </AppShell>
  );
}
