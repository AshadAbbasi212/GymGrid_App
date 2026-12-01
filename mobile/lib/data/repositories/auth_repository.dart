import '../models/auth_models.dart';
import '../services/api_client.dart';
import '../services/token_storage.dart';

class ForgotPasswordResult {
  const ForgotPasswordResult({required this.message, this.resetToken});
  final String message;
  final String? resetToken;
}

class AuthRepository {
  AuthRepository({
    required ApiClient apiClient,
    required TokenStorage tokenStorage,
  })  : _api = apiClient,
        _storage = tokenStorage;

  final ApiClient _api;
  final TokenStorage _storage;

  Future<UserModel?> restoreSession() async {
    final token = await _storage.getAccessToken();
    final refresh = await _storage.getRefreshToken();
    if ((token == null || token.isEmpty) && (refresh == null || refresh.isEmpty)) {
      return null;
    }
    try {
      final json = await _api.getJson('/auth/me');
      return UserModel.fromJson(json);
    } catch (_) {
      await _storage.clearTokens();
      return null;
    }
  }

  Future<UserModel> login({
    required String usernameOrEmail,
    required String password,
  }) async {
    final json = await _api.postJson(
      '/auth/login',
      authenticated: false,
      body: {
        'username': usernameOrEmail.trim(),
        'password': password,
      },
    );
    final tokens = TokenResponse.fromJson(json);
    await _storage.saveTokens(
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
    );
    return tokens.user;
  }

  Future<UserModel> registerGymAdmin({
    required String username,
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    String phone = '',
    String address = '',
  }) async {
    final json = await _api.postJson(
      '/auth/register',
      authenticated: false,
      body: {
        'username': username.trim(),
        'email': email.trim(),
        'password': password,
        'first_name': firstName.trim(),
        'last_name': lastName.trim(),
        'phone': phone.trim(),
        'address': address.trim(),
      },
    );
    final tokens = TokenResponse.fromJson(json);
    await _storage.saveTokens(
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
    );
    return tokens.user;
  }

  Future<UserModel> fetchMe() async {
    final json = await _api.getJson('/auth/me');
    return UserModel.fromJson(json);
  }

  Future<UserModel> updateProfile({
    String? firstName,
    String? lastName,
    String? phone,
    String? address,
  }) async {
    final json = await _api.patchJson(
      '/auth/me',
      body: {
        if (firstName != null) 'first_name': firstName.trim(),
        if (lastName != null) 'last_name': lastName.trim(),
        if (phone != null) 'phone': phone.trim(),
        if (address != null) 'address': address.trim(),
      },
    );
    return UserModel.fromJson(json);
  }

  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final json = await _api.postJson(
      '/auth/change-password',
      body: {
        'current_password': currentPassword,
        'new_password': newPassword,
      },
    );
    return json['message'] as String? ?? 'Password changed.';
  }

  Future<ForgotPasswordResult> forgotPassword(String emailOrUsername) async {
    final json = await _api.postJson(
      '/auth/forgot-password',
      authenticated: false,
      body: {'email': emailOrUsername.trim()},
    );
    return ForgotPasswordResult(
      message: json['message'] as String? ?? 'Password reset link requested.',
      resetToken: json['reset_token'] as String?,
    );
  }

  Future<String> resetPassword({
    required String token,
    required String newPassword,
    String? email,
  }) async {
    final json = await _api.postJson(
      '/auth/reset-password',
      authenticated: false,
      body: {
        'token': token.trim(),
        'new_password': newPassword,
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      },
    );
    return json['message'] as String? ?? 'Password reset successfully.';
  }

  Future<void> logout() async {
    try {
      await _api.postJson('/auth/logout');
    } catch (_) {
      // Clear local credentials even if server token is already revoked.
    } finally {
      await _storage.clearTokens();
    }
  }
}
