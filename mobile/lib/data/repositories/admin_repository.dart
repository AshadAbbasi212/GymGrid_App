import 'dart:typed_data';

import '../models/coaching_models.dart';
import '../models/common_models.dart';
import '../models/gym_models.dart';
import '../models/member_models.dart';
import '../models/operations_models.dart';
import '../services/api_client.dart';

class AdminRepository {
  AdminRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  // --- Gyms & Dashboard ---

  Future<GymModel?> getMyGym() async {
    final json = await _api.getJson('/gyms');
    final page = PaginatedResponse.fromJson(json, GymModel.fromJson);
    return page.items.isEmpty ? null : page.items.first;
  }

  Future<GymModel> createGym({
    required String name,
    required String address,
    required String contactNumber,
    required String currency,
  }) async {
    final json = await _api.postJson(
      '/gyms',
      body: {
        'name': name.trim(),
        'address': address.trim(),
        'contact_number': contactNumber.trim(),
        'currency': currency.trim().toUpperCase(),
        'is_active': true,
      },
    );
    return GymModel.fromJson(json);
  }

  Future<GymModel> updateGym(
    int gymId, {
    String? name,
    String? address,
    String? contactNumber,
    String? currency,
    bool? isActive,
  }) async {
    final json = await _api.patchJson(
      '/gyms/$gymId',
      body: {
        if (name != null) 'name': name.trim(),
        if (address != null) 'address': address.trim(),
        if (contactNumber != null) 'contact_number': contactNumber.trim(),
        if (currency != null) 'currency': currency.trim().toUpperCase(),
        'is_active': ?isActive,
      },
    );
    return GymModel.fromJson(json);
  }

  Future<DashboardStats> getDashboardStats() async {
    final json = await _api.getJson('/dashboard/stats');
    return DashboardStats.fromJson(json);
  }

  // --- Notifications & Reminders ---

  Future<InAppNotificationsResponse> getNotifications({int limit = 25}) async {
    final json = await _api.getJson(
      '/reminders/notifications',
      query: {'limit': '$limit'},
    );
    return InAppNotificationsResponse.fromJson(json);
  }

  Future<void> markNotificationsRead([int? notificationId]) async {
    await _api.postJson(
      '/reminders/notifications/read',
      body: notificationId == null ? null : {'notification_id': notificationId},
    );
  }

  Future<PaginatedResponse<ReminderLogModel>> getReminders({
    String? reminderType,
    String? search,
    int page = 1,
  }) async {
    final json = await _api.getJson(
      '/reminders',
      query: {
        'reminder_type': reminderType,
        'search': search,
        'page': '$page',
        'page_size': '30',
      },
    );
    return PaginatedResponse.fromJson(json, ReminderLogModel.fromJson);
  }

  Future<Map<String, dynamic>> runReminderSweep() => _api.postJson('/reminders/run');

  // --- Members ---

  Future<PaginatedResponse<MemberModel>> listMembers({
    String? status,
    int? planId,
    String? search,
    int page = 1,
    int pageSize = 30,
  }) async {
    final json = await _api.getJson(
      '/members',
      query: {
        'status': status,
        'plan_id': planId?.toString(),
        'search': search,
        'page': '$page',
        'page_size': '$pageSize',
      },
    );
    return PaginatedResponse.fromJson(json, MemberModel.fromJson);
  }

  Future<MemberModel> getMember(int memberId) async {
    final json = await _api.getJson('/members/$memberId');
    return MemberModel.fromJson(json);
  }

  Future<MemberModel> createMember({
    required String username,
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    String phone = '',
    String address = '',
    int? membershipPlanId,
    int? lockerId,
    int? assignedTrainerId,
    bool isActive = true,
    String paymentMethod = 'cash',
    String paymentStatus = 'paid',
  }) async {
    final json = await _api.postJson(
      '/members',
      body: {
        'username': username.trim(),
        'email': email.trim(),
        'password': password,
        'first_name': firstName.trim(),
        'last_name': lastName.trim(),
        'phone': phone.trim(),
        'address': address.trim(),
        'membership_plan_id': ?membershipPlanId,
        'locker_id': ?lockerId,
        'assigned_trainer_id': ?assignedTrainerId,
        'is_active': isActive,
        'create_initial_payment': membershipPlanId != null,
        'payment_method': paymentMethod,
        'payment_status': paymentStatus,
      },
    );
    return MemberModel.fromJson(json);
  }

  Future<MemberModel> assignMemberPlan(
    int memberId, {
    required int membershipPlanId,
    String paymentMethod = 'cash',
    String paymentStatus = 'paid',
  }) async {
    final json = await _api.postJson(
      '/members/$memberId/assign-plan',
      body: {
        'membership_plan_id': membershipPlanId,
        'create_payment': true,
        'payment_method': paymentMethod,
        'payment_status': paymentStatus,
      },
    );
    return MemberModel.fromJson(json);
  }

  Future<MemberModel> assignMemberTrainer(int memberId, int? trainerId) async {
    final json = await _api.postJson(
      '/members/$memberId/assign-trainer',
      body: {'trainer_id': trainerId},
    );
    return MemberModel.fromJson(json);
  }

  Future<MemberModel> setMemberActive(int memberId, bool active) async {
    final endpoint = active ? '/members/$memberId/activate' : '/members/$memberId/deactivate';
    final json = await _api.postJson(endpoint);
    return MemberModel.fromJson(json);
  }

  Future<void> deleteMember(int memberId) => _api.deleteJson('/members/$memberId');

  // --- Plans ---

  Future<PaginatedResponse<MembershipPlanModel>> listPlans({
    bool? isActive,
    String? search,
  }) async {
    final json = await _api.getJson(
      '/plans',
      query: {
        if (isActive != null) 'is_active': isActive.toString(),
        'search': search,
        'page_size': '100',
      },
    );
    return PaginatedResponse.fromJson(json, MembershipPlanModel.fromJson);
  }

  Future<MembershipPlanModel> createPlan({
    required String name,
    required double price,
    required int durationInDays,
    String? description,
  }) async {
    final json = await _api.postJson(
      '/plans',
      body: {
        'name': name.trim(),
        'price': price.toStringAsFixed(2),
        'duration_in_days': durationInDays,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
        'is_active': true,
      },
    );
    return MembershipPlanModel.fromJson(json);
  }

  Future<MembershipPlanModel> updatePlan(
    int planId, {
    String? name,
    double? price,
    int? durationInDays,
    String? description,
    bool? isActive,
  }) async {
    final json = await _api.patchJson(
      '/plans/$planId',
      body: {
        if (name != null) 'name': name.trim(),
        if (price != null) 'price': price.toStringAsFixed(2),
        'duration_in_days': ?durationInDays,
        if (description != null) 'description': description.trim(),
        'is_active': ?isActive,
      },
    );
    return MembershipPlanModel.fromJson(json);
  }

  Future<void> deletePlan(int planId) => _api.deleteJson('/plans/$planId');

  // --- Lockers ---

  Future<PaginatedResponse<LockerModel>> listLockers({
    bool? isAvailable,
    String? search,
  }) async {
    final json = await _api.getJson(
      '/lockers',
      query: {
        if (isAvailable != null) 'is_available': isAvailable.toString(),
        'search': search,
        'page_size': '100',
      },
    );
    return PaginatedResponse.fromJson(json, LockerModel.fromJson);
  }

  Future<LockerModel> createLocker(String lockerNumber) async {
    final json = await _api.postJson('/lockers', body: {'locker_number': lockerNumber.trim()});
    return LockerModel.fromJson(json);
  }

  Future<String> bulkCreateLockers({
    required int count,
    String prefix = 'L-',
    int startNumber = 1,
    int zeroPad = 2,
  }) async {
    final json = await _api.postJson(
      '/lockers/bulk',
      body: {
        'count': count,
        'prefix': prefix.trim(),
        'start_number': startNumber,
        'zero_pad': zeroPad,
      },
    );
    return json['message'] as String? ?? 'Lockers created.';
  }

  Future<LockerModel> assignLocker(int lockerId, int memberId) async {
    final json = await _api.postJson(
      '/lockers/$lockerId/assign',
      body: {'member_id': memberId},
    );
    return LockerModel.fromJson(json);
  }

  Future<LockerModel> unassignLocker(int lockerId) async {
    final json = await _api.postJson('/lockers/$lockerId/unassign');
    return LockerModel.fromJson(json);
  }

  Future<void> deleteLocker(int lockerId) => _api.deleteJson('/lockers/$lockerId');

  // --- Attendance ---

  Future<AttendanceSummary> getAttendanceSummary({String? date}) async {
    final json = await _api.getJson(
      '/attendance/summary',
      query: {'attendance_date': date},
    );
    return AttendanceSummary.fromJson(json);
  }

  Future<PaginatedResponse<AttendanceRecordModel>> listAttendance({
    String? status,
    String? date,
    String? search,
  }) async {
    final json = await _api.getJson(
      '/attendance',
      query: {
        'status': status,
        'attendance_date': date,
        'search': search,
        'page_size': '50',
      },
    );
    return PaginatedResponse.fromJson(json, AttendanceRecordModel.fromJson);
  }

  Future<AttendanceRecordModel> checkInMember(int memberId, {String? notes}) async {
    final json = await _api.postJson(
      '/attendance/check-in',
      body: {
        'member_id': memberId,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return AttendanceRecordModel.fromJson(json);
  }

  Future<AttendanceRecordModel> checkOutRecord(int recordId) async {
    final json = await _api.postJson('/attendance/$recordId/check-out');
    return AttendanceRecordModel.fromJson(json);
  }

  // --- Payments & Receipts ---

  Future<PaginatedResponse<PaymentModel>> listPayments({
    String? status,
    String? search,
    int page = 1,
  }) async {
    final json = await _api.getJson(
      '/payments',
      query: {
        'status': status,
        'search': search,
        'page': '$page',
        'page_size': '40',
      },
    );
    return PaginatedResponse.fromJson(json, PaymentModel.fromJson);
  }

  Future<PaginatedResponse<OverdueFeeModel>> listOverdueFees({String? search}) async {
    final json = await _api.getJson(
      '/payments/overdue',
      query: {'search': search, 'page_size': '50'},
    );
    return PaginatedResponse.fromJson(json, OverdueFeeModel.fromJson);
  }

  Future<PaymentModel> createPayment({
    required int memberId,
    required double amount,
    String paymentMethod = 'cash',
    String status = 'paid',
    String? notes,
  }) async {
    final json = await _api.postJson(
      '/payments',
      body: {
        'member_id': memberId,
        'amount': amount.toStringAsFixed(2),
        'payment_method': paymentMethod,
        'status': status,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return PaymentModel.fromJson(json);
  }

  Future<PaymentModel> updatePaymentStatus(int paymentId, String status) async {
    final json = await _api.patchJson('/payments/$paymentId', body: {'status': status});
    return PaymentModel.fromJson(json);
  }

  Future<Uint8List> downloadReceiptPdf(int paymentId) =>
      _api.getBytes('/payments/$paymentId/receipt');

  // --- Store & POS ---

  Future<PaginatedResponse<StoreProductModel>> listStoreProducts({
    String? category,
    String? search,
  }) async {
    final json = await _api.getJson(
      '/store/products',
      query: {'category': category, 'search': search, 'page_size': '100'},
    );
    return PaginatedResponse.fromJson(json, StoreProductModel.fromJson);
  }

  Future<StoreProductModel> createStoreProduct({
    required String name,
    required String category,
    required double price,
    required int stockQuantity,
    String? description,
  }) async {
    final json = await _api.postJson(
      '/store/products',
      body: {
        'name': name.trim(),
        'category': category,
        'price': price.toStringAsFixed(2),
        'stock_quantity': stockQuantity,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
        'is_active': true,
      },
    );
    return StoreProductModel.fromJson(json);
  }

  Future<StoreProductModel> updateStoreProduct(
    int productId, {
    int? stockQuantity,
    bool? isActive,
  }) async {
    final json = await _api.patchJson(
      '/store/products/$productId',
      body: {
        'stock_quantity': ?stockQuantity,
        'is_active': ?isActive,
      },
    );
    return StoreProductModel.fromJson(json);
  }

  Future<PaginatedResponse<StoreOrderModel>> listStoreOrders({String? status}) async {
    final json = await _api.getJson(
      '/store/orders',
      query: {'status': status, 'page_size': '50'},
    );
    return PaginatedResponse.fromJson(json, StoreOrderModel.fromJson);
  }

  Future<StoreOrderModel> createStoreOrder({
    required int productId,
    required int quantity,
    int? memberId,
    String paymentMethod = 'cash',
    String status = 'paid',
    String? notes,
  }) async {
    final json = await _api.postJson(
      '/store/orders',
      body: {
        'product_id': productId,
        'quantity': quantity,
        'member_id': ?memberId,
        'payment_method': paymentMethod,
        'status': status,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return StoreOrderModel.fromJson(json);
  }

  Future<StoreOrderModel> updateStoreOrderStatus(int orderId, String status) async {
    final json = await _api.patchJson('/store/orders/$orderId', body: {'status': status});
    return StoreOrderModel.fromJson(json);
  }

  // --- Trainers ---

  Future<PaginatedResponse<TrainerModel>> listTrainers({String? search}) async {
    final json = await _api.getJson(
      '/trainers',
      query: {'search': search, 'page_size': '50'},
    );
    return PaginatedResponse.fromJson(json, TrainerModel.fromJson);
  }

  Future<TrainerModel> createTrainer({
    required String username,
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    String phone = '',
    required String specialty,
    String? bio,
    double hourlyRate = 0,
    int experienceYears = 1,
  }) async {
    final json = await _api.postJson(
      '/trainers',
      body: {
        'username': username.trim(),
        'email': email.trim(),
        'password': password,
        'first_name': firstName.trim(),
        'last_name': lastName.trim(),
        'phone': phone.trim(),
        'specialty': specialty.trim(),
        if (bio != null && bio.trim().isNotEmpty) 'bio': bio.trim(),
        'hourly_rate': hourlyRate.toStringAsFixed(2),
        'experience_years': experienceYears,
        'is_available_for_booking': true,
        'seed_default_availability': true,
      },
    );
    return TrainerModel.fromJson(json);
  }

  Future<void> deleteTrainer(int trainerId) => _api.deleteJson('/trainers/$trainerId');

  // --- Reports, Expenses & Audit Logs ---

  Future<MonthlyReport> getMonthlyReport({int months = 6}) async {
    final json = await _api.getJson('/reports/monthly', query: {'months': '$months'});
    return MonthlyReport.fromJson(json);
  }

  Future<PaginatedResponse<GymExpenseModel>> listExpenses({String? category}) async {
    final json = await _api.getJson(
      '/reports/expenses',
      query: {'category': category, 'page_size': '50'},
    );
    return PaginatedResponse.fromJson(json, GymExpenseModel.fromJson);
  }

  Future<GymExpenseModel> createExpense({
    required String title,
    required String category,
    required double amount,
    String? notes,
  }) async {
    final json = await _api.postJson(
      '/reports/expenses',
      body: {
        'title': title.trim(),
        'category': category,
        'amount': amount.toStringAsFixed(2),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return GymExpenseModel.fromJson(json);
  }

  Future<void> deleteExpense(int expenseId) => _api.deleteJson('/reports/expenses/$expenseId');

  Future<Uint8List> exportRevenueCsv() => _api.getBytes('/reports/export/revenue.csv');

  Future<PaginatedResponse<AuditLogModel>> listAuditLogs({
    String? entityType,
    String? search,
  }) async {
    final json = await _api.getJson(
      '/audit-logs',
      query: {'entity_type': entityType, 'search': search, 'page_size': '50'},
    );
    return PaginatedResponse.fromJson(json, AuditLogModel.fromJson);
  }
}
