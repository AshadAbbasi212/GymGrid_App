import '../../core/utils/formatters.dart';

class DashboardStats {
  const DashboardStats({
    required this.totalMembers,
    required this.activeMembers,
    required this.inactiveMembers,
    required this.pendingActivationCount,
    required this.expiringSoon,
    required this.expiredMembers,
    required this.currency,
    required this.revenueThisMonth,
    required this.pendingPaymentsCount,
    required this.pendingPaymentsAmount,
    required this.unpaidOrOverdueCount,
    required this.totalLockers,
    required this.availableLockers,
    required this.occupiedLockers,
    required this.totalPlans,
  });

  final int totalMembers;
  final int activeMembers;
  final int inactiveMembers;
  final int pendingActivationCount;
  final int expiringSoon;
  final int expiredMembers;
  final String currency;
  final double revenueThisMonth;
  final int pendingPaymentsCount;
  final double pendingPaymentsAmount;
  final int unpaidOrOverdueCount;
  final int totalLockers;
  final int availableLockers;
  final int occupiedLockers;
  final int totalPlans;

  factory DashboardStats.fromJson(Map<String, dynamic> json) {
    return DashboardStats(
      totalMembers: (json['total_members'] as num?)?.toInt() ?? 0,
      activeMembers: (json['active_members'] as num?)?.toInt() ?? 0,
      inactiveMembers: (json['inactive_members'] as num?)?.toInt() ?? 0,
      pendingActivationCount: (json['pending_activation_count'] as num?)?.toInt() ?? 0,
      expiringSoon: (json['expiring_soon'] as num?)?.toInt() ?? 0,
      expiredMembers: (json['expired_members'] as num?)?.toInt() ?? 0,
      currency: json['currency'] as String? ?? 'USD',
      revenueThisMonth: parseDecimal(json['revenue_this_month']),
      pendingPaymentsCount: (json['pending_payments_count'] as num?)?.toInt() ?? 0,
      pendingPaymentsAmount: parseDecimal(json['pending_payments_amount']),
      unpaidOrOverdueCount: (json['unpaid_or_overdue_count'] as num?)?.toInt() ?? 0,
      totalLockers: (json['total_lockers'] as num?)?.toInt() ?? 0,
      availableLockers: (json['available_lockers'] as num?)?.toInt() ?? 0,
      occupiedLockers: (json['occupied_lockers'] as num?)?.toInt() ?? 0,
      totalPlans: (json['total_plans'] as num?)?.toInt() ?? 0,
    );
  }
}

class AttendanceSummary {
  const AttendanceSummary({
    this.attendanceDate,
    required this.totalVisits,
    required this.currentlyCheckedIn,
    required this.completedSessions,
  });

  final DateTime? attendanceDate;
  final int totalVisits;
  final int currentlyCheckedIn;
  final int completedSessions;

  factory AttendanceSummary.fromJson(Map<String, dynamic> json) {
    return AttendanceSummary(
      attendanceDate: parseDateTime(json['attendance_date']),
      totalVisits: (json['total_visits'] as num?)?.toInt() ?? 0,
      currentlyCheckedIn: (json['currently_checked_in'] as num?)?.toInt() ?? 0,
      completedSessions: (json['completed_sessions'] as num?)?.toInt() ?? 0,
    );
  }
}

class AttendanceRecordModel {
  const AttendanceRecordModel({
    required this.id,
    required this.memberId,
    required this.gymId,
    required this.memberName,
    required this.memberEmail,
    this.planName,
    this.attendanceDate,
    this.checkInAt,
    this.checkOutAt,
    this.notes,
    this.warnings = const [],
  });

  final int id;
  final int memberId;
  final int gymId;
  final String memberName;
  final String memberEmail;
  final String? planName;
  final DateTime? attendanceDate;
  final DateTime? checkInAt;
  final DateTime? checkOutAt;
  final String? notes;
  final List<String> warnings;

  factory AttendanceRecordModel.fromJson(Map<String, dynamic> json) {
    final rawWarnings = json['warnings'] as List<dynamic>? ?? const <dynamic>[];
    return AttendanceRecordModel(
      id: (json['id'] as num).toInt(),
      memberId: (json['member_id'] as num).toInt(),
      gymId: (json['gym_id'] as num).toInt(),
      memberName: json['member_name'] as String? ?? '',
      memberEmail: json['member_email'] as String? ?? '',
      planName: json['plan_name'] as String?,
      attendanceDate: parseDateTime(json['attendance_date']),
      checkInAt: parseDateTime(json['check_in_at']),
      checkOutAt: parseDateTime(json['check_out_at']),
      notes: json['notes'] as String?,
      warnings: rawWarnings.map((e) => e.toString()).toList(),
    );
  }
}

class InAppNotification {
  const InAppNotification({
    required this.id,
    required this.reminderType,
    required this.memberId,
    required this.memberName,
    required this.gymId,
    required this.gymName,
    required this.title,
    required this.message,
    required this.isRead,
    this.sentAt,
    required this.actionHref,
  });

  final int id;
  final String reminderType;
  final int memberId;
  final String memberName;
  final int gymId;
  final String gymName;
  final String title;
  final String message;
  final bool isRead;
  final DateTime? sentAt;
  final String actionHref;

  factory InAppNotification.fromJson(Map<String, dynamic> json) {
    return InAppNotification(
      id: (json['id'] as num).toInt(),
      reminderType: json['reminder_type'] as String? ?? '',
      memberId: (json['member_id'] as num).toInt(),
      memberName: json['member_name'] as String? ?? '',
      gymId: (json['gym_id'] as num).toInt(),
      gymName: json['gym_name'] as String? ?? '',
      title: json['title'] as String? ?? '',
      message: json['message'] as String? ?? '',
      isRead: json['is_read'] as bool? ?? false,
      sentAt: parseDateTime(json['sent_at']),
      actionHref: json['action_href'] as String? ?? '',
    );
  }
}

class InAppNotificationsResponse {
  const InAppNotificationsResponse({
    required this.unreadCount,
    required this.items,
  });

  final int unreadCount;
  final List<InAppNotification> items;

  factory InAppNotificationsResponse.fromJson(Map<String, dynamic> json) {
    final raw = (json['items'] as List<dynamic>? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    return InAppNotificationsResponse(
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
      items: raw.map(InAppNotification.fromJson).toList(),
    );
  }
}

class ReminderLogModel {
  const ReminderLogModel({
    required this.id,
    required this.memberId,
    required this.gymId,
    required this.memberName,
    required this.reminderType,
    required this.recipientEmail,
    required this.subject,
    required this.message,
    this.sentAt,
  });

  final int id;
  final int memberId;
  final int gymId;
  final String memberName;
  final String reminderType;
  final String recipientEmail;
  final String subject;
  final String message;
  final DateTime? sentAt;

  factory ReminderLogModel.fromJson(Map<String, dynamic> json) {
    return ReminderLogModel(
      id: (json['id'] as num).toInt(),
      memberId: (json['member_id'] as num).toInt(),
      gymId: (json['gym_id'] as num).toInt(),
      memberName: json['member_name'] as String? ?? '',
      reminderType: json['reminder_type'] as String? ?? '',
      recipientEmail: json['recipient_email'] as String? ?? '',
      subject: json['subject'] as String? ?? '',
      message: json['message'] as String? ?? '',
      sentAt: parseDateTime(json['sent_at']),
    );
  }
}

class StoreProductModel {
  const StoreProductModel({
    required this.id,
    required this.gymId,
    this.gymName,
    required this.gymCurrency,
    required this.name,
    required this.category,
    this.description,
    required this.price,
    required this.stockQuantity,
    required this.isActive,
  });

  final int id;
  final int gymId;
  final String? gymName;
  final String gymCurrency;
  final String name;
  final String category;
  final String? description;
  final double price;
  final int stockQuantity;
  final bool isActive;

  factory StoreProductModel.fromJson(Map<String, dynamic> json) {
    return StoreProductModel(
      id: (json['id'] as num).toInt(),
      gymId: (json['gym_id'] as num).toInt(),
      gymName: json['gym_name'] as String?,
      gymCurrency: json['gym_currency'] as String? ?? 'USD',
      name: json['name'] as String? ?? '',
      category: json['category'] as String? ?? 'supplement',
      description: json['description'] as String?,
      price: parseDecimal(json['price']),
      stockQuantity: (json['stock_quantity'] as num?)?.toInt() ?? 0,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class StoreOrderModel {
  const StoreOrderModel({
    required this.id,
    required this.gymId,
    this.gymName,
    required this.gymCurrency,
    this.memberId,
    this.memberName,
    this.productId,
    required this.productName,
    required this.productCategory,
    required this.quantity,
    required this.unitPrice,
    required this.totalAmount,
    required this.paymentMethod,
    required this.status,
    this.notes,
    this.purchasedAt,
  });

  final int id;
  final int gymId;
  final String? gymName;
  final String gymCurrency;
  final int? memberId;
  final String? memberName;
  final int? productId;
  final String productName;
  final String productCategory;
  final int quantity;
  final double unitPrice;
  final double totalAmount;
  final String paymentMethod;
  final String status;
  final String? notes;
  final DateTime? purchasedAt;

  factory StoreOrderModel.fromJson(Map<String, dynamic> json) {
    return StoreOrderModel(
      id: (json['id'] as num).toInt(),
      gymId: (json['gym_id'] as num).toInt(),
      gymName: json['gym_name'] as String?,
      gymCurrency: json['gym_currency'] as String? ?? 'USD',
      memberId: (json['member_id'] as num?)?.toInt(),
      memberName: json['member_name'] as String?,
      productId: (json['product_id'] as num?)?.toInt(),
      productName: json['product_name'] as String? ?? '',
      productCategory: json['product_category'] as String? ?? 'supplement',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      unitPrice: parseDecimal(json['unit_price']),
      totalAmount: parseDecimal(json['total_amount']),
      paymentMethod: json['payment_method'] as String? ?? 'card',
      status: json['status'] as String? ?? 'pending',
      notes: json['notes'] as String?,
      purchasedAt: parseDateTime(json['purchased_at']),
    );
  }
}

class GymExpenseModel {
  const GymExpenseModel({
    required this.id,
    required this.gymId,
    this.recordedByName,
    required this.gymCurrency,
    required this.title,
    required this.category,
    required this.amount,
    this.expenseDate,
    this.notes,
  });

  final int id;
  final int gymId;
  final String? recordedByName;
  final String gymCurrency;
  final String title;
  final String category;
  final double amount;
  final DateTime? expenseDate;
  final String? notes;

  factory GymExpenseModel.fromJson(Map<String, dynamic> json) {
    return GymExpenseModel(
      id: (json['id'] as num).toInt(),
      gymId: (json['gym_id'] as num).toInt(),
      recordedByName: json['recorded_by_name'] as String?,
      gymCurrency: json['gym_currency'] as String? ?? 'USD',
      title: json['title'] as String? ?? '',
      category: json['category'] as String? ?? 'other',
      amount: parseDecimal(json['amount']),
      expenseDate: parseDateTime(json['expense_date']),
      notes: json['notes'] as String?,
    );
  }
}

class MonthlyReportRow {
  const MonthlyReportRow({
    required this.month,
    required this.revenuePaid,
    required this.membershipRevenue,
    required this.storeRevenue,
    required this.pendingAmount,
    required this.failedAmount,
    required this.expensesTotal,
    required this.netProfit,
    required this.paymentsCount,
    required this.storeOrdersCount,
    required this.newMembers,
    required this.attendanceCheckIns,
  });

  final String month;
  final double revenuePaid;
  final double membershipRevenue;
  final double storeRevenue;
  final double pendingAmount;
  final double failedAmount;
  final double expensesTotal;
  final double netProfit;
  final int paymentsCount;
  final int storeOrdersCount;
  final int newMembers;
  final int attendanceCheckIns;

  factory MonthlyReportRow.fromJson(Map<String, dynamic> json) {
    return MonthlyReportRow(
      month: json['month'] as String? ?? '',
      revenuePaid: parseDecimal(json['revenue_paid']),
      membershipRevenue: parseDecimal(json['membership_revenue']),
      storeRevenue: parseDecimal(json['store_revenue']),
      pendingAmount: parseDecimal(json['pending_amount']),
      failedAmount: parseDecimal(json['failed_amount']),
      expensesTotal: parseDecimal(json['expenses_total']),
      netProfit: parseDecimal(json['net_profit']),
      paymentsCount: (json['payments_count'] as num?)?.toInt() ?? 0,
      storeOrdersCount: (json['store_orders_count'] as num?)?.toInt() ?? 0,
      newMembers: (json['new_members'] as num?)?.toInt() ?? 0,
      attendanceCheckIns: (json['attendance_check_ins'] as num?)?.toInt() ?? 0,
    );
  }
}

class PlanBreakdownRow {
  const PlanBreakdownRow({
    required this.planId,
    required this.planName,
    required this.memberCount,
    required this.activeCount,
    required this.price,
  });

  final int planId;
  final String planName;
  final int memberCount;
  final int activeCount;
  final double price;

  factory PlanBreakdownRow.fromJson(Map<String, dynamic> json) {
    return PlanBreakdownRow(
      planId: (json['plan_id'] as num).toInt(),
      planName: json['plan_name'] as String? ?? '',
      memberCount: (json['member_count'] as num?)?.toInt() ?? 0,
      activeCount: (json['active_count'] as num?)?.toInt() ?? 0,
      price: parseDecimal(json['price']),
    );
  }
}

class MonthlyReport {
  const MonthlyReport({
    required this.currency,
    required this.months,
    required this.plans,
    required this.totalRevenue,
    required this.membershipRevenue,
    required this.storeRevenue,
    required this.totalPending,
    required this.totalExpenses,
    required this.netProfit,
    required this.totalMembers,
    required this.activeMembers,
  });

  final String currency;
  final List<MonthlyReportRow> months;
  final List<PlanBreakdownRow> plans;
  final double totalRevenue;
  final double membershipRevenue;
  final double storeRevenue;
  final double totalPending;
  final double totalExpenses;
  final double netProfit;
  final int totalMembers;
  final int activeMembers;

  factory MonthlyReport.fromJson(Map<String, dynamic> json) {
    final rawMonths = (json['months'] as List<dynamic>? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    final rawPlans = (json['plans'] as List<dynamic>? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    return MonthlyReport(
      currency: json['currency'] as String? ?? 'USD',
      months: rawMonths.map(MonthlyReportRow.fromJson).toList(),
      plans: rawPlans.map(PlanBreakdownRow.fromJson).toList(),
      totalRevenue: parseDecimal(json['total_revenue']),
      membershipRevenue: parseDecimal(json['membership_revenue']),
      storeRevenue: parseDecimal(json['store_revenue']),
      totalPending: parseDecimal(json['total_pending']),
      totalExpenses: parseDecimal(json['total_expenses']),
      netProfit: parseDecimal(json['net_profit']),
      totalMembers: (json['total_members'] as num?)?.toInt() ?? 0,
      activeMembers: (json['active_members'] as num?)?.toInt() ?? 0,
    );
  }
}

class AuditLogModel {
  const AuditLogModel({
    required this.id,
    required this.actorUsername,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.summary,
    this.changesJson,
    this.createdAt,
  });

  final int id;
  final String actorUsername;
  final String entityType;
  final int entityId;
  final String action;
  final String summary;
  final String? changesJson;
  final DateTime? createdAt;

  factory AuditLogModel.fromJson(Map<String, dynamic> json) {
    return AuditLogModel(
      id: (json['id'] as num).toInt(),
      actorUsername: json['actor_username'] as String? ?? '',
      entityType: json['entity_type'] as String? ?? '',
      entityId: (json['entity_id'] as num?)?.toInt() ?? 0,
      action: json['action'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      changesJson: json['changes_json'] as String?,
      createdAt: parseDateTime(json['created_at']),
    );
  }
}
