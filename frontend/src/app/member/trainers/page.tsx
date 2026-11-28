"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Calendar, Clock, Dumbbell, UserCheck, XCircle } from "lucide-react";
import { useRouter } from "next/navigation";
import { useEffect, useState } from "react";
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
  MemberSelfProfileRead,
  PaginatedResponse,
  TrainerBookingRead,
  TrainerRead,
} from "@/lib/types";
import { formatCurrency, formatDate } from "@/lib/utils";

const DAY_SHORT = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];

export default function MemberTrainersPage() {
  const router = useRouter();
  const queryClient = useQueryClient();
  const [bookingTrainer, setBookingTrainer] = useState<TrainerRead | null>(null);
  const [sessionDate, setSessionDate] = useState(() => new Date().toISOString().slice(0, 10));
  const [startTime, setStartTime] = useState("10:00");
  const [durationMinutes, setDurationMinutes] = useState("60");
  const [goalNotes, setGoalNotes] = useState("");

  const profileQuery = useQuery({
    queryKey: ["member-me"],
    queryFn: () => apiRequest<MemberSelfProfileRead>("/member/me"),
  });

  useEffect(() => {
    if (profileQuery.data && !profileQuery.data.member) {
      router.replace("/onboarding");
    }
  }, [profileQuery.data, router]);

  const trainersQuery = useQuery({
    queryKey: ["member-gym-trainers"],
    queryFn: () =>
      apiRequest<PaginatedResponse<TrainerRead>>("/trainers", {
        params: { available_only: true, page: 1, page_size: 40 },
      }),
    enabled: Boolean(profileQuery.data?.member),
  });

  const bookingsQuery = useQuery({
    queryKey: ["member-trainer-bookings"],
    queryFn: () =>
      apiRequest<PaginatedResponse<TrainerBookingRead>>("/trainers/bookings", {
        params: { page: 1, page_size: 20 },
      }),
    enabled: Boolean(profileQuery.data?.member),
  });

  const bookMutation = useMutation({
    mutationFn: () => {
      if (!bookingTrainer) throw new Error("No trainer selected");
      return apiRequest<TrainerBookingRead>("/trainers/bookings", {
        method: "POST",
        body: JSON.stringify({
          trainer_id: bookingTrainer.id,
          session_date: sessionDate,
          start_time: startTime,
          duration_minutes: Number(durationMinutes) || 60,
          goal_notes: goalNotes.trim() || null,
        }),
      });
    },
    onSuccess: (booking) => {
      void queryClient.invalidateQueries({ queryKey: ["member-trainer-bookings"] });
      setBookingTrainer(null);
      setGoalNotes("");
      toast.success(
        `Session booked with ${booking.trainer_name} on ${formatDate(booking.session_date)} at ${booking.start_time}.`
      );
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Could not book trainer session");
    },
  });

  const cancelMutation = useMutation({
    mutationFn: (bookingId: number) =>
      apiRequest<TrainerBookingRead>(`/trainers/bookings/${bookingId}`, {
        method: "PATCH",
        body: JSON.stringify({ status: "cancelled" }),
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["member-trainer-bookings"] });
      toast.success("Booking cancelled.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to cancel booking");
    },
  });

  const member = profileQuery.data?.member;
  const trainers = trainersQuery.data?.items ?? [];
  const bookings = bookingsQuery.data?.items ?? [];

  return (
    <AppShell
      title="Club Trainers & Session Booking"
      subtitle={
        member
          ? `Check trainer availability and book coaching sessions at ${member.gym_name}`
          : "Browse trainers and book 1-on-1 sessions"
      }
    >
      {member?.assigned_trainer_name && (
        <Card className="border-emerald-500/30 bg-emerald-500/5">
          <CardContent className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 py-4">
            <div className="flex items-center gap-3">
              <UserCheck className="h-5 w-5 text-emerald-600 dark:text-[#d9f99d]" />
              <div>
                <p className="text-sm font-semibold">
                  Assigned Primary Coach: {member.assigned_trainer_name}
                </p>
                {member.assigned_trainer_specialty && (
                  <p className="text-xs text-muted-foreground">
                    Specialty: {member.assigned_trainer_specialty}
                  </p>
                )}
              </div>
            </div>
            <Badge variant="success" dot>
              Assigned by Club
            </Badge>
          </CardContent>
        </Card>
      )}

      {/* Available Trainers Grid */}
      <Card>
        <CardHeader className="border-b border-border/60">
          <CardTitle className="flex items-center gap-2 text-base">
            <Dumbbell className="h-4 w-4 text-muted-foreground" />
            Available Club Trainers
          </CardTitle>
          <CardDescription>
            Pick a coach matching your goal and book an open weekly availability window
          </CardDescription>
        </CardHeader>
        <CardContent className="pt-6">
          {trainersQuery.isLoading || profileQuery.isLoading ? (
            <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
              {[...Array(3)].map((_, i) => (
                <Skeleton key={i} className="h-52 rounded-2xl" />
              ))}
            </div>
          ) : trainers.length === 0 ? (
            <EmptyState
              icon={<Dumbbell className="h-6 w-6" />}
              title="No trainers available yet"
              description="Ask your gym administrator to add trainers for session booking."
            />
          ) : (
            <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
              {trainers.map((tr) => (
                <div
                  key={tr.id}
                  className="flex flex-col justify-between rounded-2xl border border-border bg-card p-5 space-y-4"
                >
                  <div className="space-y-3">
                    <div className="flex items-start justify-between gap-3">
                      <div className="flex items-center gap-3">
                        <Avatar name={tr.full_name} size="md" />
                        <div>
                          <h3 className="font-semibold text-base">{tr.full_name}</h3>
                          <p className="text-xs text-muted-foreground">{tr.specialty}</p>
                        </div>
                      </div>
                      <Badge variant="secondary">
                        {formatCurrency(tr.hourly_rate, tr.gym_currency)}/hr
                      </Badge>
                    </div>
                    {tr.bio && (
                      <p className="text-xs text-muted-foreground leading-relaxed line-clamp-2">
                        {tr.bio}
                      </p>
                    )}
                    <div className="space-y-1">
                      <p className="text-[11px] font-semibold uppercase tracking-wider text-muted-foreground">
                        Weekly Availability
                      </p>
                      <div className="flex flex-wrap gap-1.5">
                        {tr.availabilities.length === 0 ? (
                          <span className="text-xs text-muted-foreground">Flexible schedule</span>
                        ) : (
                          tr.availabilities.map((slot) => (
                            <span
                              key={slot.id}
                              className="rounded-md bg-muted px-2 py-0.5 font-mono text-[10px] text-foreground"
                            >
                              {DAY_SHORT[slot.day_of_week]} {slot.start_time}–{slot.end_time}
                            </span>
                          ))
                        )}
                      </div>
                    </div>
                  </div>
                  <div className="pt-3 border-t border-border/70 flex items-center justify-between">
                    <span className="text-xs text-muted-foreground">
                      {tr.experience_years} yrs exp
                    </span>
                    <Button size="sm" onClick={() => setBookingTrainer(tr)}>
                      <Calendar className="h-3.5 w-3.5" />
                      Book Session
                    </Button>
                  </div>
                </div>
              ))}
            </div>
          )}
        </CardContent>
      </Card>

      {/* My Bookings */}
      <Card>
        <CardHeader className="border-b border-border/60">
          <CardTitle className="flex items-center gap-2 text-base">
            <Clock className="h-4 w-4 text-muted-foreground" />
            My Booked Training Sessions
          </CardTitle>
        </CardHeader>
        <CardContent className="p-0">
          {bookings.length === 0 ? (
            <div className="p-6">
              <EmptyState
                icon={Calendar}
                title="No bookings yet"
                description="Choose any trainer above to book your first session."
              />
            </div>
          ) : (
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Date &amp; Time</TableHead>
                  <TableHead>Trainer</TableHead>
                  <TableHead>Notes</TableHead>
                  <TableHead>Status</TableHead>
                  <TableHead className="text-right">Action</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {bookings.map((b) => (
                  <TableRow key={b.id}>
                    <TableCell className="tabular-nums">
                      <p className="font-semibold">{formatDate(b.session_date)}</p>
                      <p className="text-xs text-muted-foreground">
                        {b.start_time} · {b.duration_minutes} min
                      </p>
                    </TableCell>
                    <TableCell>
                      <p className="font-semibold">{b.trainer_name}</p>
                      <p className="text-xs text-muted-foreground">{b.trainer_specialty}</p>
                    </TableCell>
                    <TableCell className="text-xs text-muted-foreground max-w-xs">
                      {b.trainer_notes || b.goal_notes || "—"}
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
                    <TableCell className="text-right">
                      {(b.status === "pending" || b.status === "confirmed") && (
                        <Button
                          size="sm"
                          variant="ghost"
                          disabled={cancelMutation.isPending}
                          onClick={() => cancelMutation.mutate(b.id)}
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

      {/* Book Session Dialog */}
      <Dialog
        open={Boolean(bookingTrainer)}
        onClose={() => setBookingTrainer(null)}
        title={bookingTrainer ? `Book Session with ${bookingTrainer.full_name}` : "Book Trainer"}
        description={
          bookingTrainer
            ? `${bookingTrainer.specialty} · Double-booking on the same slot is prevented automatically.`
            : ""
        }
      >
        <div className="space-y-4">
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="book-date">Session Date</Label>
              <Input
                id="book-date"
                type="date"
                min={new Date().toISOString().slice(0, 10)}
                value={sessionDate}
                onChange={(e) => setSessionDate(e.target.value)}
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="book-time">Start Time</Label>
              <Input
                id="book-time"
                type="time"
                value={startTime}
                onChange={(e) => setStartTime(e.target.value)}
              />
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="book-duration">Duration</Label>
            <Select
              id="book-duration"
              value={durationMinutes}
              onChange={(e) => setDurationMinutes(e.target.value)}
            >
              <option value="30">30 minutes</option>
              <option value="45">45 minutes</option>
              <option value="60">60 minutes</option>
              <option value="90">90 minutes</option>
            </Select>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="book-notes">Focus / Goals (optional)</Label>
            <Input
              id="book-notes"
              placeholder="e.g. Squat depth check or shoulder mobility..."
              value={goalNotes}
              onChange={(e) => setGoalNotes(e.target.value)}
            />
          </div>
          <div className="flex justify-end gap-2 pt-3 border-t border-border">
            <Button type="button" variant="outline" onClick={() => setBookingTrainer(null)}>
              Cancel
            </Button>
            <Button
              type="button"
              disabled={bookMutation.isPending}
              onClick={() => bookMutation.mutate()}
            >
              {bookMutation.isPending ? "Booking..." : "Confirm Booking"}
            </Button>
          </div>
        </div>
      </Dialog>
    </AppShell>
  );
}
