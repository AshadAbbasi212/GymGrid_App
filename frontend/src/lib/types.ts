import type { components } from "@/lib/api-types";

export type UserRole = "super_admin" | "gym_admin" | "trainer" | "member";
export type PaymentMethod = components["schemas"]["PaymentMethod"];
export type PaymentStatus = components["schemas"]["PaymentStatus"];
export type RequestStatus = components["schemas"]["RequestStatus"];

export type UserRead = Omit<components["schemas"]["UserRead"], "role"> & {
  role: UserRole;
  trainer_id?: number | null;
};
export type TokenResponse = components["schemas"]["TokenResponse"];
export type MessageResponse = components["schemas"]["MessageResponse"];

export type GymRead = components["schemas"]["GymRead"];
export type GymCreate = components["schemas"]["GymCreate"];
export type GymUpdate = components["schemas"]["GymUpdate"];
export type PublicGymWithPlans = components["schemas"]["PublicGymWithPlans"];

export type GymAdminRead = components["schemas"]["GymAdminRead"];
export type GymAdminCreate = components["schemas"]["GymAdminCreate"];
export type GymAdminUpdate = components["schemas"]["GymAdminUpdate"];

export type GymRequestRead = components["schemas"]["GymRequestRead"];
export type GymRequestCreate = components["schemas"]["GymRequestCreate"];
export type GymRequestUpdate = components["schemas"]["GymRequestUpdate"];
export type GymRequestProvision = components["schemas"]["GymRequestProvision"];
export type GymRequestProvisionResponse = components["schemas"]["GymRequestProvisionResponse"];

export type MembershipPlanRead = components["schemas"]["MembershipPlanRead"];
export type MembershipPlanCreate = components["schemas"]["MembershipPlanCreate"];
export type MembershipPlanUpdate = components["schemas"]["MembershipPlanUpdate"];

export type MemberRead = components["schemas"]["MemberRead"] & {
  assigned_trainer_id?: number | null;
  assigned_trainer_name?: string | null;
  assigned_trainer_specialty?: string | null;
};
export type MemberDetailRead = Omit<components["schemas"]["MemberDetailRead"], keyof MemberRead> &
  MemberRead;
export type MemberCreate = components["schemas"]["MemberCreate"];
export type MemberUpdate = components["schemas"]["MemberUpdate"];
export type MemberAssignPlanRequest = components["schemas"]["MemberAssignPlanRequest"];
export type MemberOnboardRequest = components["schemas"]["MemberOnboardRequest"];
export type MemberChangePlanRequest = components["schemas"]["MemberChangePlanRequest"];
export interface MemberSelfProfileRead {
  user: UserRead;
  member: MemberDetailRead | null;
}

export type PaymentRead = components["schemas"]["PaymentRead"];
export type PaymentCreate = components["schemas"]["PaymentCreate"];
export type PaymentUpdate = components["schemas"]["PaymentUpdate"];
export type OverdueFeeRead = components["schemas"]["OverdueFeeRead"];

export type LockerRead = components["schemas"]["LockerRead"];
export type LockerCreate = components["schemas"]["LockerCreate"];
export type LockerUpdate = components["schemas"]["LockerUpdate"];
export type LockerAssignRequest = components["schemas"]["LockerAssignRequest"];

export type DashboardStatsRead = components["schemas"]["DashboardStatsRead"];

export type ReminderType = components["schemas"]["ReminderType"];
export type AttendanceRead = components["schemas"]["AttendanceRead"];
export type AttendanceSummaryRead = components["schemas"]["AttendanceSummaryRead"];
export type ReminderLogRead = components["schemas"]["ReminderLogRead"];
export type InAppNotificationRead = Omit<components["schemas"]["InAppNotificationRead"], "reminder_type"> & {
  reminder_type: string;
};
export interface InAppNotificationsResponse {
  unread_count: number;
  items: InAppNotificationRead[];
}
export type NotificationMarkReadRequest = components["schemas"]["NotificationMarkReadRequest"];
export type ReminderRunSummary = components["schemas"]["ReminderRunSummary"];
export type AuditLogRead = components["schemas"]["AuditLogRead"];

export interface MonthlyReportRow {
  month: string;
  revenue_paid: string;
  membership_revenue: string;
  store_revenue: string;
  pending_amount: string;
  failed_amount: string;
  expenses_total: string;
  net_profit: string;
  payments_count: number;
  store_orders_count: number;
  new_members: number;
  attendance_check_ins: number;
}

export interface PlanBreakdownRow {
  plan_id: number;
  plan_name: string;
  member_count: number;
  active_count: number;
  price: string;
}

export interface MonthlyReportRead {
  currency: string;
  months: MonthlyReportRow[];
  plans: PlanBreakdownRow[];
  total_revenue: string;
  membership_revenue: string;
  store_revenue: string;
  total_pending: string;
  total_expenses: string;
  net_profit: string;
  total_members: number;
  active_members: number;
}

export type ExpenseCategory =
  | "rent"
  | "utilities"
  | "equipment"
  | "salaries"
  | "supplies"
  | "maintenance"
  | "marketing"
  | "other";

export interface GymExpenseRead {
  id: number;
  gym_id: number;
  recorded_by_user_id: number | null;
  recorded_by_name: string | null;
  gym_currency: string;
  title: string;
  category: ExpenseCategory;
  amount: string;
  expense_date: string;
  notes: string | null;
  created_at: string;
  updated_at: string;
}

export type ProductCategory = "supplement" | "drink" | "snack" | "gear" | "other";
export type StoreOrderStatus = "paid" | "pending" | "cancelled";

export interface StoreProductRead {
  id: number;
  gym_id: number;
  gym_name: string | null;
  gym_currency: string;
  name: string;
  category: ProductCategory;
  description: string | null;
  price: string;
  stock_quantity: number;
  is_active: boolean;
  created_at: string;
  updated_at: string;
}

export interface StoreOrderRead {
  id: number;
  gym_id: number;
  gym_name: string | null;
  gym_currency: string;
  member_id: number | null;
  member_name: string | null;
  member_email: string | null;
  product_id: number | null;
  product_name: string;
  product_category: ProductCategory;
  quantity: number;
  unit_price: string;
  total_amount: string;
  payment_method: PaymentMethod;
  status: StoreOrderStatus;
  notes: string | null;
  purchased_at: string;
}

export interface PaginatedResponse<T> {
  items: T[];
  total: number;
  page: number;
  page_size: number;
  total_pages: number;
}

export interface LockerBulkCreateResponse {
  created_count: number;
  skipped_count: number;
  first_locker_number: string | null;
  last_locker_number: string | null;
  message: string;
  created_lockers: LockerRead[];
}

export type BookingStatus = "pending" | "confirmed" | "completed" | "cancelled";
export type FitnessGoal = "fat_loss" | "muscle_gain" | "strength" | "endurance" | "general_fitness";
export type ExperienceLevel = "beginner" | "intermediate" | "advanced";

export interface TrainerAvailabilityRead {
  id: number;
  trainer_id: number;
  gym_id: number;
  day_of_week: number;
  start_time: string;
  end_time: string;
  is_active: boolean;
}

export interface TrainerRead {
  id: number;
  user_id: number;
  gym_id: number;
  gym_name: string;
  gym_currency: string;
  username: string;
  email: string;
  first_name: string;
  last_name: string;
  full_name: string;
  phone: string;
  specialty: string;
  bio: string | null;
  hourly_rate: string;
  experience_years: number;
  is_available_for_booking: boolean;
  is_active: boolean;
  assigned_members_count: number;
  availabilities: TrainerAvailabilityRead[];
  created_at: string;
}

export interface TrainerBookingRead {
  id: number;
  gym_id: number;
  trainer_id: number;
  trainer_name: string;
  trainer_specialty: string;
  member_id: number;
  member_name: string;
  member_email: string;
  session_date: string;
  start_time: string;
  duration_minutes: number;
  status: BookingStatus;
  goal_notes: string | null;
  trainer_notes: string | null;
  created_at: string;
  updated_at: string;
}

export interface BodyProfileRead {
  id: number;
  member_id: number;
  weight_kg: string;
  height_cm: string;
  age: number | null;
  fitness_goal: FitnessGoal;
  experience_level: ExperienceLevel;
  workout_days_per_week: number;
  injuries_or_notes: string | null;
  bmi: string;
  bmi_category: string;
  updated_at: string;
}

export interface WorkoutLogRead {
  id: number;
  member_id: number;
  gym_id: number;
  workout_date: string;
  workout_type: string;
  muscle_groups: string;
  exercises_summary: string;
  duration_minutes: number;
  calories_burned: number | null;
  notes: string | null;
  created_at: string;
}

export interface WorkoutSplitRecommendation {
  title: string;
  workout_type: string;
  muscle_groups: string;
  exercises_summary: string;
  duration_minutes: number;
  estimated_calories: number;
  rationale: string;
}

export interface FitnessRecommendationResponse {
  generated_by: string;
  summary: string;
  bmi: string | null;
  bmi_category: string | null;
  daily_calorie_target: number;
  protein_target_g: number;
  todays_focus: WorkoutSplitRecommendation;
  weekly_plan: WorkoutSplitRecommendation[];
}

export interface FitnessStatsRead {
  workouts_this_week: number;
  total_workouts: number;
  current_streak_days: number;
  last_workout_type: string | null;
  muscle_counts: Record<string, number>;
}

export interface FitnessDashboardResponse {
  profile: BodyProfileRead | null;
  stats: FitnessStatsRead;
}

export interface TrainerMemberProgressRead {
  member_id: number;
  member_name: string;
  member_email: string;
  plan_name: string | null;
  body_profile: BodyProfileRead | null;
  recent_workouts: WorkoutLogRead[];
  stats: FitnessStatsRead;
}

export interface TrainerPortalRead {
  trainer: TrainerRead;
  assigned_members_count: number;
  pending_bookings_count: number;
  confirmed_bookings_count: number;
}
