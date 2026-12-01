import '../../core/utils/formatters.dart';

class GymModel {
  const GymModel({
    required this.id,
    required this.name,
    required this.address,
    required this.contactNumber,
    required this.currency,
    required this.isActive,
    this.createdAt,
    this.updatedAt,
    this.memberCount = 0,
    this.planCount = 0,
    this.lockerCount = 0,
    this.adminCount = 0,
  });

  final int id;
  final String name;
  final String address;
  final String contactNumber;
  final String currency;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int memberCount;
  final int planCount;
  final int lockerCount;
  final int adminCount;

  factory GymModel.fromJson(Map<String, dynamic> json) {
    return GymModel(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? '',
      address: json['address'] as String? ?? '',
      contactNumber: json['contact_number'] as String? ?? '',
      currency: json['currency'] as String? ?? 'USD',
      isActive: json['is_active'] as bool? ?? true,
      createdAt: parseDateTime(json['created_at']),
      updatedAt: parseDateTime(json['updated_at']),
      memberCount: (json['member_count'] as num?)?.toInt() ?? 0,
      planCount: (json['plan_count'] as num?)?.toInt() ?? 0,
      lockerCount: (json['locker_count'] as num?)?.toInt() ?? 0,
      adminCount: (json['admin_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class MembershipPlanModel {
  const MembershipPlanModel({
    required this.id,
    required this.gymId,
    this.gymName,
    required this.gymCurrency,
    required this.name,
    required this.price,
    required this.durationInDays,
    this.description,
    required this.isActive,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final int gymId;
  final String? gymName;
  final String gymCurrency;
  final String name;
  final double price;
  final int durationInDays;
  final String? description;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory MembershipPlanModel.fromJson(Map<String, dynamic> json) {
    return MembershipPlanModel(
      id: (json['id'] as num).toInt(),
      gymId: (json['gym_id'] as num).toInt(),
      gymName: json['gym_name'] as String?,
      gymCurrency: json['gym_currency'] as String? ?? 'USD',
      name: json['name'] as String? ?? '',
      price: parseDecimal(json['price']),
      durationInDays: (json['duration_in_days'] as num?)?.toInt() ?? 30,
      description: json['description'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: parseDateTime(json['created_at']),
      updatedAt: parseDateTime(json['updated_at']),
    );
  }
}

class LockerModel {
  const LockerModel({
    required this.id,
    required this.gymId,
    this.gymName,
    required this.lockerNumber,
    required this.isAvailable,
    this.assignedMemberId,
    this.assignedMemberName,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final int gymId;
  final String? gymName;
  final String lockerNumber;
  final bool isAvailable;
  final int? assignedMemberId;
  final String? assignedMemberName;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory LockerModel.fromJson(Map<String, dynamic> json) {
    return LockerModel(
      id: (json['id'] as num).toInt(),
      gymId: (json['gym_id'] as num).toInt(),
      gymName: json['gym_name'] as String?,
      lockerNumber: json['locker_number'] as String? ?? '',
      isAvailable: json['is_available'] as bool? ?? true,
      assignedMemberId: (json['assigned_member_id'] as num?)?.toInt(),
      assignedMemberName: json['assigned_member_name'] as String?,
      createdAt: parseDateTime(json['created_at']),
      updatedAt: parseDateTime(json['updated_at']),
    );
  }
}
