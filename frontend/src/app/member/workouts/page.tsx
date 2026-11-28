"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  Activity,
  CheckCircle2,
  Dumbbell,
  Flame,
  Plus,
  Sparkles,
  Trash2,
  Zap,
} from "lucide-react";
import { useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import { toast } from "sonner";
import { AppShell } from "@/components/app-shell";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Dialog } from "@/components/ui/dialog";
import { EmptyState } from "@/components/ui/empty-state";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Pagination } from "@/components/ui/pagination";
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
import { Textarea } from "@/components/ui/textarea";
import { ApiError, apiRequest } from "@/lib/api-client";
import type {
  BodyProfileRead,
  ExperienceLevel,
  FitnessDashboardResponse,
  FitnessGoal,
  FitnessRecommendationResponse,
  MemberSelfProfileRead,
  PaginatedResponse,
  WorkoutLogRead,
  WorkoutSplitRecommendation,
} from "@/lib/types";
import { formatDate } from "@/lib/utils";

const QUICK_SPLITS = [
  { type: "Leg Day", muscles: "Quads, Hamstrings, Glutes, Calves" },
  { type: "Chest Day", muscles: "Chest, Front Delts, Triceps" },
  { type: "Back + Biceps", muscles: "Lats, Upper Back, Rear Delts, Biceps" },
  { type: "Leg + Arms", muscles: "Quads, Hamstrings, Biceps, Triceps" },
  { type: "Cardio", muscles: "Cardiovascular, Core" },
  { type: "Full Body", muscles: "Full Body Strength & Conditioning" },
];

export default function MemberWorkoutsPage() {
  const router = useRouter();
  const queryClient = useQueryClient();

  const [weightInput, setWeightInput] = useState<string | null>(null);
  const [heightInput, setHeightInput] = useState<string | null>(null);
  const [ageInput, setAgeInput] = useState<string | null>(null);
  const [goalInput, setGoalInput] = useState<FitnessGoal | null>(null);
  const [levelInput, setLevelInput] = useState<ExperienceLevel | null>(null);
  const [daysInput, setDaysInput] = useState<string | null>(null);
  const [injuriesInput, setInjuriesInput] = useState<string | null>(null);

  const [logDialogOpen, setLogDialogOpen] = useState(false);
  const [workoutDate, setWorkoutDate] = useState(() => new Date().toISOString().slice(0, 10));
  const [workoutType, setWorkoutType] = useState("Leg Day");
  const [muscleGroups, setMuscleGroups] = useState("Quads, Hamstrings, Glutes, Calves");
  const [exercisesSummary, setExercisesSummary] = useState("");
  const [durationMinutes, setDurationMinutes] = useState("45");
  const [caloriesBurned, setCaloriesBurned] = useState("350");
  const [workoutNotes, setWorkoutNotes] = useState("");
  const [logPage, setLogPage] = useState(1);

  const memberQuery = useQuery({
    queryKey: ["member-me"],
    queryFn: () => apiRequest<MemberSelfProfileRead>("/member/me"),
  });

  useEffect(() => {
    if (memberQuery.data && !memberQuery.data.member) {
      router.replace("/onboarding");
    }
  }, [memberQuery.data, router]);

  const fitnessQuery = useQuery({
    queryKey: ["member-fitness-profile"],
    queryFn: () => apiRequest<FitnessDashboardResponse>("/fitness/profile"),
    enabled: Boolean(memberQuery.data?.member),
  });

  const savedProfile = fitnessQuery.data?.profile;
  const weightKg = weightInput ?? (savedProfile ? String(savedProfile.weight_kg) : "70");
  const heightCm = heightInput ?? (savedProfile ? String(savedProfile.height_cm) : "175");
  const age = ageInput ?? (savedProfile?.age ? String(savedProfile.age) : "25");
  const fitnessGoal = goalInput ?? savedProfile?.fitness_goal ?? "muscle_gain";
  const experienceLevel = levelInput ?? savedProfile?.experience_level ?? "beginner";
  const daysPerWeek = daysInput ?? (savedProfile ? String(savedProfile.workout_days_per_week) : "4");
  const injuries = injuriesInput ?? (savedProfile?.injuries_or_notes || "");

  const setWeightKg = setWeightInput;
  const setHeightCm = setHeightInput;
  const setAge = setAgeInput;
  const setFitnessGoal = setGoalInput;
  const setExperienceLevel = setLevelInput;
  const setDaysPerWeek = setDaysInput;
  const setInjuries = setInjuriesInput;

  const recQuery = useQuery({
    queryKey: ["member-fitness-recommendations"],
    queryFn: () => apiRequest<FitnessRecommendationResponse>("/fitness/recommendations"),
    enabled: Boolean(memberQuery.data?.member),
  });

  const workoutsQuery = useQuery({
    queryKey: ["member-workout-logs", logPage],
    queryFn: () =>
      apiRequest<PaginatedResponse<WorkoutLogRead>>("/fitness/workouts", {
        params: { page: logPage, page_size: 10 },
      }),
    enabled: Boolean(memberQuery.data?.member),
  });

  const saveProfileMutation = useMutation({
    mutationFn: () =>
      apiRequest<BodyProfileRead>("/fitness/profile", {
        method: "PUT",
        body: JSON.stringify({
          weight_kg: Number(weightKg),
          height_cm: Number(heightCm),
          age: age ? Number(age) : null,
          fitness_goal: fitnessGoal,
          experience_level: experienceLevel,
          workout_days_per_week: Number(daysPerWeek) || 4,
          injuries_or_notes: injuries.trim() || null,
        }),
      }),
    onSuccess: (saved) => {
      void queryClient.invalidateQueries({ queryKey: ["member-fitness-profile"] });
      void queryClient.invalidateQueries({ queryKey: ["member-fitness-recommendations"] });
      toast.success(`Body metrics saved (BMI ${saved.bmi} — ${saved.bmi_category}).`);
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to save body metrics");
    },
  });

  const logWorkoutMutation = useMutation({
    mutationFn: () =>
      apiRequest<WorkoutLogRead>("/fitness/workouts", {
        method: "POST",
        body: JSON.stringify({
          workout_date: workoutDate,
          workout_type: workoutType,
          muscle_groups: muscleGroups,
          exercises_summary: exercisesSummary,
          duration_minutes: Number(durationMinutes) || 45,
          calories_burned: caloriesBurned ? Number(caloriesBurned) : null,
          notes: workoutNotes.trim() || null,
        }),
      }),
    onSuccess: (created) => {
      void queryClient.invalidateQueries({ queryKey: ["member-workout-logs"] });
      void queryClient.invalidateQueries({ queryKey: ["member-fitness-profile"] });
      void queryClient.invalidateQueries({ queryKey: ["member-fitness-recommendations"] });
      setLogDialogOpen(false);
      setWorkoutNotes("");
      toast.success(`Logged ${created.workout_type} for ${formatDate(created.workout_date)}.`);
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to log workout");
    },
  });

  const deleteLogMutation = useMutation({
    mutationFn: (id: number) => apiRequest(`/fitness/workouts/${id}`, { method: "DELETE" }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["member-workout-logs"] });
      void queryClient.invalidateQueries({ queryKey: ["member-fitness-profile"] });
      void queryClient.invalidateQueries({ queryKey: ["member-fitness-recommendations"] });
      toast.success("Workout entry removed.");
    },
  });

  const openLogFromRecommendation = (rec: WorkoutSplitRecommendation) => {
    setWorkoutDate(new Date().toISOString().slice(0, 10));
    setWorkoutType(rec.workout_type);
    setMuscleGroups(rec.muscle_groups);
    setExercisesSummary(rec.exercises_summary);
    setDurationMinutes(String(rec.duration_minutes));
    setCaloriesBurned(String(rec.estimated_calories));
    setWorkoutNotes("Logged from AI Coach recommendation");
    setLogDialogOpen(true);
  };

  const stats = fitnessQuery.data?.stats;
  const profile = fitnessQuery.data?.profile;
  const rec = recQuery.data;
  const logs = workoutsQuery.data?.items ?? [];

  return (
    <AppShell
      title="Body Metrics, AI Coach & Workout Log"
      subtitle="Track your height, weight & BMI, get personalized AI workout recommendations, and log each training day"
      actions={
        <Button size="sm" onClick={() => setLogDialogOpen(true)}>
          <Plus className="h-4 w-4" />
          Log Today&apos;s Workout
        </Button>
      }
    >
      {/* Consistency & Muscle Split Balance Strip */}
      <MetricStrip>
        <StatCard
          label="Body Mass Index (BMI)"
          value={profile ? profile.bmi : "—"}
          subtext={profile ? profile.bmi_category : "Save height & weight below"}
          icon={<Activity className="h-4 w-4" />}
          accent="indigo"
        />
        <StatCard
          label="Workouts This Week"
          value={stats?.workouts_this_week ?? 0}
          subtext={`${stats?.total_workouts ?? 0} total sessions logged`}
          icon={<Dumbbell className="h-4 w-4" />}
          accent="emerald"
        />
        <StatCard
          label="Consistency Streak"
          value={`${stats?.current_streak_days ?? 0} day(s)`}
          subtext={
            stats?.last_workout_type
              ? `Last session: ${stats.last_workout_type}`
              : "Log today to start streak"
          }
          icon={<Flame className="h-4 w-4" />}
          accent="amber"
        />
        <StatCard
          label="AI Calorie Target"
          value={rec ? `${rec.daily_calorie_target} kcal` : "—"}
          subtext={rec ? `Protein goal: ~${rec.protein_target_g}g / day` : "Goal nutrition estimate"}
          icon={<Zap className="h-4 w-4" />}
          accent="sky"
        />
      </MetricStrip>

      <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
        {/* Left: Body Metrics Form */}
        <Card className="lg:col-span-5">
          <CardHeader className="border-b border-border/60">
            <CardTitle className="text-base">My Body Metrics &amp; Goal</CardTitle>
            <CardDescription>
              Update weight, height, and goal to refresh your AI training plan
            </CardDescription>
          </CardHeader>
          <CardContent className="space-y-4 pt-5">
            <div className="grid grid-cols-3 gap-3">
              <div className="space-y-1.5">
                <Label htmlFor="bm-weight">Weight (kg)</Label>
                <Input
                  id="bm-weight"
                  type="number"
                  step="0.1"
                  value={weightKg}
                  onChange={(e) => setWeightKg(e.target.value)}
                />
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="bm-height">Height (cm)</Label>
                <Input
                  id="bm-height"
                  type="number"
                  step="0.5"
                  value={heightCm}
                  onChange={(e) => setHeightCm(e.target.value)}
                />
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="bm-age">Age</Label>
                <Input
                  id="bm-age"
                  type="number"
                  value={age}
                  onChange={(e) => setAge(e.target.value)}
                />
              </div>
            </div>

            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1.5">
                <Label htmlFor="bm-goal">Fitness Goal</Label>
                <Select
                  id="bm-goal"
                  value={fitnessGoal}
                  onChange={(e) => setFitnessGoal(e.target.value as FitnessGoal)}
                >
                  <option value="fat_loss">Fat Loss</option>
                  <option value="muscle_gain">Muscle Gain</option>
                  <option value="strength">Strength</option>
                  <option value="endurance">Endurance</option>
                  <option value="general_fitness">General Fitness</option>
                </Select>
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="bm-level">Experience Level</Label>
                <Select
                  id="bm-level"
                  value={experienceLevel}
                  onChange={(e) => setExperienceLevel(e.target.value as ExperienceLevel)}
                >
                  <option value="beginner">Beginner</option>
                  <option value="intermediate">Intermediate</option>
                  <option value="advanced">Advanced</option>
                </Select>
              </div>
            </div>

            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1.5">
                <Label htmlFor="bm-days">Days / Week</Label>
                <Select
                  id="bm-days"
                  value={daysPerWeek}
                  onChange={(e) => setDaysPerWeek(e.target.value)}
                >
                  {[2, 3, 4, 5, 6, 7].map((d) => (
                    <option key={d} value={d}>
                      {d} days / week
                    </option>
                  ))}
                </Select>
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="bm-injuries">Injuries / Notes</Label>
                <Input
                  id="bm-injuries"
                  placeholder="Optional knee/back notes"
                  value={injuries}
                  onChange={(e) => setInjuries(e.target.value)}
                />
              </div>
            </div>

            <Button
              type="button"
              className="w-full"
              disabled={saveProfileMutation.isPending}
              onClick={() => saveProfileMutation.mutate()}
            >
              {saveProfileMutation.isPending
                ? "Calculating..."
                : "Save Body Metrics & Update AI Plan"}
            </Button>

            {stats && Object.keys(stats.muscle_counts).length > 0 && (
              <div className="pt-3 border-t border-border/70 space-y-2">
                <p className="text-[11px] font-semibold uppercase tracking-wider text-muted-foreground">
                  Trained Split Balance
                </p>
                <div className="flex flex-wrap gap-1.5">
                  {Object.entries(stats.muscle_counts).map(([split, count]) => (
                    <Badge key={split} variant="secondary">
                      {split}: {count}
                    </Badge>
                  ))}
                </div>
              </div>
            )}
          </CardContent>
        </Card>

        {/* Right: AI Exercise Recommender */}
        <Card className="lg:col-span-7">
          <CardHeader className="flex flex-row items-center justify-between border-b border-border/60">
            <div>
              <CardTitle className="flex items-center gap-2 text-base">
                <Sparkles className="h-4 w-4 text-emerald-600 dark:text-[#d9f99d]" />
                AI Exercise Recommendations
              </CardTitle>
              <CardDescription>
                Tailored to your weight, height, goal, and recent muscle-split recovery
              </CardDescription>
            </div>
            {rec && <Badge variant="success">{rec.generated_by}</Badge>}
          </CardHeader>
          <CardContent className="space-y-4 pt-5">
            {recQuery.isLoading || !rec ? (
              <div className="space-y-3">
                <Skeleton className="h-20 w-full rounded-xl" />
                <Skeleton className="h-36 w-full rounded-xl" />
              </div>
            ) : (
              <>
                <p className="rounded-xl border border-border bg-muted/40 p-3.5 text-sm leading-relaxed text-foreground">
                  {rec.summary}
                </p>

                {/* Today's Highlighted Balanced Focus */}
                <div className="rounded-2xl border border-emerald-500/40 bg-[#101113] p-5 text-[#f5f5f2] space-y-3">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <Badge className="bg-[#d9f99d] text-[#101113] hover:bg-[#d9f99d]">
                      Recommended Next Session
                    </Badge>
                    <span className="font-mono text-xs text-[#9c9b94]">
                      {rec.todays_focus.duration_minutes} min · ~{rec.todays_focus.estimated_calories} kcal
                    </span>
                  </div>
                  <div>
                    <h3 className="font-display text-lg font-bold">{rec.todays_focus.title}</h3>
                    <p className="text-xs text-[#d9f99d] mt-0.5">{rec.todays_focus.muscle_groups}</p>
                  </div>
                  <p className="text-xs text-[#d6d5ce] leading-relaxed">
                    {rec.todays_focus.exercises_summary}
                  </p>
                  <div className="flex flex-wrap items-center justify-between gap-2 pt-2">
                    <span className="text-[11px] text-[#9c9b94]">{rec.todays_focus.rationale}</span>
                    <Button
                      size="sm"
                      className="bg-[#d9f99d] text-[#101113] hover:bg-[#c8f07e]"
                      onClick={() => openLogFromRecommendation(rec.todays_focus)}
                    >
                      <CheckCircle2 className="h-3.5 w-3.5" />
                      Log This Workout
                    </Button>
                  </div>
                </div>

                {/* Additional Weekly Split Cards */}
                <div className="grid gap-3 sm:grid-cols-2">
                  {rec.weekly_plan.slice(0, 4).map((split) => (
                    <div
                      key={split.title}
                      className="flex flex-col justify-between rounded-xl border border-border p-3.5 space-y-2"
                    >
                      <div>
                        <div className="flex items-center justify-between gap-2">
                          <p className="font-semibold text-sm">{split.workout_type}</p>
                          <span className="text-[11px] text-muted-foreground font-mono">
                            {split.duration_minutes}m
                          </span>
                        </div>
                        <p className="text-[11px] text-muted-foreground mt-0.5">
                          {split.muscle_groups}
                        </p>
                        <p className="text-xs text-muted-foreground mt-1.5 line-clamp-2">
                          {split.exercises_summary}
                        </p>
                      </div>
                      <Button
                        size="sm"
                        variant="outline"
                        className="w-full"
                        onClick={() => openLogFromRecommendation(split)}
                      >
                        Log {split.workout_type}
                      </Button>
                    </div>
                  ))}
                </div>
              </>
            )}
          </CardContent>
        </Card>
      </div>

      {/* Daily Workout History */}
      <Card>
        <CardHeader className="flex flex-row items-center justify-between border-b border-border/60">
          <div>
            <CardTitle className="text-base">Daily Workout History</CardTitle>
            <CardDescription>
              Track what you trained each day (Leg Day, Chest Day, Cardio, Leg + Arms, and more)
            </CardDescription>
          </div>
          <Button size="sm" onClick={() => setLogDialogOpen(true)}>
            <Plus className="h-4 w-4" />
            Log Workout
          </Button>
        </CardHeader>
        <CardContent className="p-0">
          {logs.length === 0 ? (
            <div className="p-6">
              <EmptyState
                icon={Dumbbell}
                title="No workouts logged yet"
                description="Log today's session or click 'Log This Workout' on any AI recommendation above."
              />
            </div>
          ) : (
            <>
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Date</TableHead>
                    <TableHead>Split / Workout Type</TableHead>
                    <TableHead>Exercises Performed</TableHead>
                    <TableHead>Duration &amp; Burn</TableHead>
                    <TableHead className="text-right">Delete</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {logs.map((w) => (
                    <TableRow key={w.id}>
                      <TableCell className="tabular-nums whitespace-nowrap">
                        {formatDate(w.workout_date)}
                      </TableCell>
                      <TableCell>
                        <Badge variant="default">{w.workout_type}</Badge>
                        {w.muscle_groups && (
                          <p className="text-xs text-muted-foreground mt-1">{w.muscle_groups}</p>
                        )}
                      </TableCell>
                      <TableCell className="text-xs max-w-md">
                        <p className="text-foreground">{w.exercises_summary || "—"}</p>
                        {w.notes && <p className="text-muted-foreground mt-0.5">{w.notes}</p>}
                      </TableCell>
                      <TableCell className="text-xs tabular-nums">
                        <span className="font-semibold">{w.duration_minutes} min</span>
                        {w.calories_burned ? (
                          <span className="block text-muted-foreground">
                            ~{w.calories_burned} kcal
                          </span>
                        ) : null}
                      </TableCell>
                      <TableCell className="text-right">
                        <Button
                          variant="ghost"
                          size="icon"
                          aria-label="Delete workout log"
                          onClick={() => deleteLogMutation.mutate(w.id)}
                        >
                          <Trash2 className="h-4 w-4 text-rose-500" />
                        </Button>
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
              {workoutsQuery.data && workoutsQuery.data.total_pages > 1 && (
                <Pagination
                  page={workoutsQuery.data.page}
                  totalPages={workoutsQuery.data.total_pages}
                  total={workoutsQuery.data.total}
                  onPageChange={setLogPage}
                />
              )}
            </>
          )}
        </CardContent>
      </Card>

      {/* Log Daily Workout Dialog */}
      <Dialog
        open={logDialogOpen}
        onClose={() => setLogDialogOpen(false)}
        title="Log Daily Workout"
        description="Pick a workout split or enter custom exercises completed today."
        className="max-w-lg"
      >
        <div className="space-y-4">
          <div className="space-y-1.5">
            <Label>Quick Split Presets</Label>
            <div className="flex flex-wrap gap-1.5">
              {QUICK_SPLITS.map((sp) => (
                <Button
                  key={sp.type}
                  type="button"
                  size="sm"
                  variant={workoutType === sp.type ? "default" : "outline"}
                  onClick={() => {
                    setWorkoutType(sp.type);
                    setMuscleGroups(sp.muscles);
                  }}
                >
                  {sp.type}
                </Button>
              ))}
            </div>
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="wl-type">Workout Type</Label>
              <Input
                id="wl-type"
                value={workoutType}
                onChange={(e) => setWorkoutType(e.target.value)}
                placeholder="e.g. Leg Day, Chest + Arms"
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="wl-date">Date</Label>
              <Input
                id="wl-date"
                type="date"
                value={workoutDate}
                onChange={(e) => setWorkoutDate(e.target.value)}
              />
            </div>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="wl-muscles">Muscles Trained</Label>
            <Input
              id="wl-muscles"
              value={muscleGroups}
              onChange={(e) => setMuscleGroups(e.target.value)}
              placeholder="e.g. Quads, Hamstrings, Biceps"
            />
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="wl-exercises">Exercises &amp; Sets/Reps</Label>
            <Textarea
              id="wl-exercises"
              rows={3}
              value={exercisesSummary}
              onChange={(e) => setExercisesSummary(e.target.value)}
              placeholder="e.g. Squats 4x8, Leg Press 3x12, Dumbbell Curls 3x12..."
            />
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="wl-dur">Duration (minutes)</Label>
              <Input
                id="wl-dur"
                type="number"
                min={5}
                value={durationMinutes}
                onChange={(e) => setDurationMinutes(e.target.value)}
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="wl-cal">Calories Burned (est.)</Label>
              <Input
                id="wl-cal"
                type="number"
                min={0}
                value={caloriesBurned}
                onChange={(e) => setCaloriesBurned(e.target.value)}
              />
            </div>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="wl-notes">Notes (optional)</Label>
            <Input
              id="wl-notes"
              placeholder="How did the session feel?"
              value={workoutNotes}
              onChange={(e) => setWorkoutNotes(e.target.value)}
            />
          </div>

          <div className="flex justify-end gap-2 pt-3 border-t border-border">
            <Button type="button" variant="outline" onClick={() => setLogDialogOpen(false)}>
              Cancel
            </Button>
            <Button
              type="button"
              disabled={logWorkoutMutation.isPending || !workoutType.trim()}
              onClick={() => logWorkoutMutation.mutate()}
            >
              {logWorkoutMutation.isPending ? "Saving..." : "Save Workout Log"}
            </Button>
          </div>
        </div>
      </Dialog>
    </AppShell>
  );
}
