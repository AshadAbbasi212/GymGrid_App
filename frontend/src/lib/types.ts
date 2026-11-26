import type { components } from "@/lib/api-types";

export type UserRole = components["schemas"]["UserRole"];
export type PaymentMethod = components["schemas"]["PaymentMethod"];
export type PaymentStatus = components["schemas"]["PaymentStatus"];
export type RequestStatus = components["schemas"]["RequestStatus"];

export type UserRead = components["schemas"]["UserRead"];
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

export type MemberRead = components["schemas"]["MemberRead"];
export type MemberDetailRead = components["schemas"]["MemberDetailRead"];
export type MemberCreate = components["schemas"]["MemberCreate"];
export type MemberUpdate = components["schemas"]["MemberUpdate"];
export type MemberAssignPlanRequest = components["schemas"]["MemberAssignPlanRequest"];
export type MemberOnboardRequest = components["schemas"]["MemberOnboardRequest"];
export type MemberChangePlanRequest = components["schemas"]["MemberChangePlanRequest"];
export type MemberSelfProfileRead = components["schemas"]["MemberSelfProfileRead"];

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
export type InAppNotificationRead = components["schemas"]["InAppNotificationRead"];
export type InAppNotificationsResponse = components["schemas"]["InAppNotificationsResponse"];
export type NotificationMarkReadRequest = components["schemas"]["NotificationMarkReadRequest"];
export type ReminderRunSummary = components["schemas"]["ReminderRunSummary"];
export type MonthlyReportRead = components["schemas"]["MonthlyReportRead"];
export type AuditLogRead = components["schemas"]["AuditLogRead"];

export interface PaginatedResponse<T> {
  items: T[];
  total: number;
  page: number;
  page_size: number;
  total_pages: number;
}
