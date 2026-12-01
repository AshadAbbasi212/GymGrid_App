import '../../core/utils/formatters.dart';
import 'auth_models.dart';
import 'gym_models.dart';

class PaymentModel {
  const PaymentModel({
    required this.id,
    required this.memberId,
    required this.gymId,
    this.gymName,
    required this.gymCurrency,
    this.memberName,
    this.memberEmail,
    required this.amount,
    this.paymentDate,
    this.dueDate,
    required this.isOverdue,
    required this.paymentMethod,
    required this.status,
    this.notes,
  });

  final int id;
  final int memberId;
  final int gymId;
  final String? gymName;
  final String gymCurrency;
  final String? memberName;
  final String? memberEmail;
  final double amount;
  final DateTime? paymentDate;
  final DateTime? dueDate;
  final bool isOverdue;
  final String paymentMethod;
  final String status;
  final String? notes;

  factory PaymentModel.fromJson(Map<String, dynamic> json) {
    return PaymentModel(
      id: (json['id'] as num).toInt(),
      memberId: (json['member_id'] as num).toInt(),
      gymId: (json['gym_id'] as num).toInt(),
      gymName: json['gym_name'] as String?,
      gymCurrency: json['gym_currency'] as String? ?? 'USD',
      memberName: json['member_name'] as String?,
      memberEmail: json['member_email'] as String?,
      amount: parseDecimal(json['amount']),
      paymentDate: parseDateTime(json['payment_date']),
      dueDate: parseDateTime(json['due_date']),
      isOverdue: json['is_overdue'] as bool? ?? false,
      paymentMethod: json['payment_method'] as String? ?? 'cash',
      status: json['status'] as String? ?? 'pending',
      notes: json['notes'] as String?,
    );
  }
}

class OverdueFeeModel {
  const OverdueFeeModel({
    required this.memberId,
    required this.gymId,
    required this.gymName,
    required this.gymCurrency,
    required this.memberName,
    required this.memberEmail,
    required this.phone,
    this.planName,
    required this.amountDue,
    this.dueDate,
    required this.daysOverdue,
    this.latestPaymentStatus,
  });

  final int memberId;
  final int gymId;
  final String gymName;
  final String gymCurrency;
  final String memberName;
  final String memberEmail;
  final String phone;
  final String? planName;
  final double amountDue;
  final DateTime? dueDate;
  final int daysOverdue;
  final String? latestPaymentStatus;

  factory OverdueFeeModel.fromJson(Map<String, dynamic> json) {
    return OverdueFeeModel(
      memberId: (json['member_id'] as num).toInt(),
      gymId: (json['gym_id'] as num).toInt(),
      gymName: json['gym_name'] as String? ?? '',
      gymCurrency: json['gym_currency'] as String? ?? 'USD',
      memberName: json['member_name'] as String? ?? '',
      memberEmail: json['member_email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      planName: json['plan_name'] as String?,
      amountDue: parseDecimal(json['amount_due']),
      dueDate: parseDateTime(json['due_date']),
      daysOverdue: (json['days_overdue'] as num?)?.toInt() ?? 0,
      latestPaymentStatus: json['latest_payment_status'] as String?,
    );
  }
}

class MemberModel {
  const MemberModel({
    required this.id,
    required this.userId,
    required this.gymId,
    required this.gymName,
    required this.gymCurrency,
    required this.username,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.fullName,
    required this.phone,
    required this.address,
    this.membershipPlanId,
    this.membershipPlanName,
    this.membershipPlanPrice,
    this.membershipPlanDurationDays,
    this.startDate,
    this.endDate,
    this.dueDate,
    required this.isActive,
    required this.isExpired,
    required this.isOverdue,
    this.daysRemaining,
    this.latestPaymentStatus,
    this.lockerId,
    this.lockerNumber,
    this.assignedTrainerId,
    this.assignedTrainerName,
    this.assignedTrainerSpecialty,
    this.plan,
    this.locker,
    this.payments = const [],
  });

  final int id;
  final int userId;
  final int gymId;
  final String gymName;
  final String gymCurrency;
  final String username;
  final String email;
  final String firstName;
  final String lastName;
  final String fullName;
  final String phone;
  final String address;
  final int? membershipPlanId;
  final String? membershipPlanName;
  final String? membershipPlanPrice;
  final int? membershipPlanDurationDays;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? dueDate;
  final bool isActive;
  final bool isExpired;
  final bool isOverdue;
  final int? daysRemaining;
  final String? latestPaymentStatus;
  final int? lockerId;
  final String? lockerNumber;
  final int? assignedTrainerId;
  final String? assignedTrainerName;
  final String? assignedTrainerSpecialty;
  final MembershipPlanModel? plan;
  final LockerModel? locker;
  final List<PaymentModel> payments;

  String get qrPayload => 'GYMGRID:MEMBER:$id:$gymId';

  factory MemberModel.fromJson(Map<String, dynamic> json) {
    final rawPayments = json['payments'] as List<dynamic>?;
    return MemberModel(
      id: (json['id'] as num).toInt(),
      userId: (json['user_id'] as num).toInt(),
      gymId: (json['gym_id'] as num).toInt(),
      gymName: json['gym_name'] as String? ?? '',
      gymCurrency: json['gym_currency'] as String? ?? 'USD',
      username: json['username'] as String? ?? '',
      email: json['email'] as String? ?? '',
      firstName: json['first_name'] as String? ?? '',
      lastName: json['last_name'] as String? ?? '',
      fullName: json['full_name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      address: json['address'] as String? ?? '',
      membershipPlanId: (json['membership_plan_id'] as num?)?.toInt(),
      membershipPlanName: json['membership_plan_name'] as String?,
      membershipPlanPrice: json['membership_plan_price']?.toString(),
      membershipPlanDurationDays: (json['membership_plan_duration_days'] as num?)?.toInt(),
      startDate: parseDateTime(json['start_date']),
      endDate: parseDateTime(json['end_date']),
      dueDate: parseDateTime(json['due_date']),
      isActive: json['is_active'] as bool? ?? false,
      isExpired: json['is_expired'] as bool? ?? false,
      isOverdue: json['is_overdue'] as bool? ?? false,
      daysRemaining: (json['days_remaining'] as num?)?.toInt(),
      latestPaymentStatus: json['latest_payment_status'] as String?,
      lockerId: (json['locker_id'] as num?)?.toInt(),
      lockerNumber: json['locker_number'] as String?,
      assignedTrainerId: (json['assigned_trainer_id'] as num?)?.toInt(),
      assignedTrainerName: json['assigned_trainer_name'] as String?,
      assignedTrainerSpecialty: json['assigned_trainer_specialty'] as String?,
      plan: json['plan'] is Map<String, dynamic>
          ? MembershipPlanModel.fromJson(json['plan'] as Map<String, dynamic>)
          : null,
      locker: json['locker'] is Map<String, dynamic>
          ? LockerModel.fromJson(json['locker'] as Map<String, dynamic>)
          : null,
      payments: rawPayments == null
          ? const []
          : rawPayments
              .cast<Map<String, dynamic>>()
              .map(PaymentModel.fromJson)
              .toList(),
    );
  }
}

class MemberSelfProfile {
  const MemberSelfProfile({required this.user, this.member});

  final UserModel user;
  final MemberModel? member;

  factory MemberSelfProfile.fromJson(Map<String, dynamic> json) {
    return MemberSelfProfile(
      user: UserModel.fromJson(json['user'] as Map<String, dynamic>),
      member: json['member'] is Map<String, dynamic>
          ? MemberModel.fromJson(json['member'] as Map<String, dynamic>)
          : null,
    );
  }
}
