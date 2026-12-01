import '../../core/utils/formatters.dart';

enum UserRole {
  gymAdmin('gym_admin'),
  trainer('trainer'),
  member('member');

  const UserRole(this.apiValue);
  final String apiValue;

  static UserRole fromApi(String? value) {
    return UserRole.values.firstWhere(
      (role) => role.apiValue == value,
      orElse: () => UserRole.member,
    );
  }
}

class UserModel {
  const UserModel({
    required this.id,
    required this.username,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.fullName,
    required this.role,
    required this.phone,
    required this.address,
    required this.isActive,
    this.gymId,
    this.memberId,
    this.trainerId,
    this.createdAt,
  });

  final int id;
  final String username;
  final String email;
  final String firstName;
  final String lastName;
  final String fullName;
  final UserRole role;
  final String phone;
  final String address;
  final bool isActive;
  final int? gymId;
  final int? memberId;
  final int? trainerId;
  final DateTime? createdAt;

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: (json['id'] as num).toInt(),
      username: json['username'] as String? ?? '',
      email: json['email'] as String? ?? '',
      firstName: json['first_name'] as String? ?? '',
      lastName: json['last_name'] as String? ?? '',
      fullName: json['full_name'] as String? ?? '',
      role: UserRole.fromApi(json['role'] as String?),
      phone: json['phone'] as String? ?? '',
      address: json['address'] as String? ?? '',
      isActive: json['is_active'] as bool? ?? true,
      gymId: (json['gym_id'] as num?)?.toInt(),
      memberId: (json['member_id'] as num?)?.toInt(),
      trainerId: (json['trainer_id'] as num?)?.toInt(),
      createdAt: parseDateTime(json['created_at']),
    );
  }
}

class TokenResponse {
  const TokenResponse({
    required this.accessToken,
    required this.refreshToken,
    required this.tokenType,
    required this.expiresIn,
    required this.user,
  });

  final String accessToken;
  final String refreshToken;
  final String tokenType;
  final int expiresIn;
  final UserModel user;

  factory TokenResponse.fromJson(Map<String, dynamic> json) {
    return TokenResponse(
      accessToken: json['access_token'] as String,
      refreshToken: json['refresh_token'] as String,
      tokenType: json['token_type'] as String? ?? 'bearer',
      expiresIn: (json['expires_in'] as num?)?.toInt() ?? 1800,
      user: UserModel.fromJson(json['user'] as Map<String, dynamic>),
    );
  }
}
