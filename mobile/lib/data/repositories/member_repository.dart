import 'dart:typed_data';

import '../models/coaching_models.dart';
import '../models/common_models.dart';
import '../models/gym_models.dart';
import '../models/member_models.dart';
import '../models/operations_models.dart';
import '../services/api_client.dart';

class MemberRepository {
  MemberRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<MemberSelfProfile> getMyProfile() async {
    final json = await _api.getJson('/member/me');
    return MemberSelfProfile.fromJson(json);
  }

  Future<List<MembershipPlanModel>> getMyGymPlans() async {
    final json = await _api.getJson('/plans', query: {'page_size': '100'});
    return PaginatedResponse.fromJson(json, MembershipPlanModel.fromJson).items;
  }

  Future<MemberModel> changePlan({
    required int membershipPlanId,
    required String paymentMethod,
  }) async {
    final json = await _api.postJson(
      '/member/me/change-plan',
      body: {
        'membership_plan_id': membershipPlanId,
        'payment_method': paymentMethod,
      },
    );
    return MemberModel.fromJson(json);
  }

  Future<PaginatedResponse<PaymentModel>> getMyPayments() async {
    final json = await _api.getJson('/member/me/payments', query: {'page_size': '40'});
    return PaginatedResponse.fromJson(json, PaymentModel.fromJson);
  }

  Future<LockerModel?> getMyLocker() async {
    final json = await _api.getNullableJson('/member/me/locker');
    return json == null ? null : LockerModel.fromJson(json);
  }

  Future<PaginatedResponse<AttendanceRecordModel>> getMyAttendance() async {
    final json = await _api.getJson('/member/me/attendance', query: {'page_size': '30'});
    return PaginatedResponse.fromJson(json, AttendanceRecordModel.fromJson);
  }

  Future<InAppNotificationsResponse> getNotifications() async {
    final json = await _api.getJson('/member/me/notifications', query: {'limit': '30'});
    return InAppNotificationsResponse.fromJson(json);
  }

  Future<void> markNotificationsRead([int? notificationId]) async {
    await _api.postJson(
      '/member/me/notifications/read',
      body: notificationId == null ? null : {'notification_id': notificationId},
    );
  }

  Future<Uint8List> downloadReceiptPdf(int paymentId) =>
      _api.getBytes('/payments/$paymentId/receipt');

  // --- Fitness & AI Coach ---

  Future<FitnessDashboardModel> getFitnessProfile() async {
    final json = await _api.getJson('/fitness/profile');
    return FitnessDashboardModel.fromJson(json);
  }

  Future<BodyProfileModel> saveBodyProfile({
    required double weightKg,
    required double heightCm,
    int? age,
    required String fitnessGoal,
    required String experienceLevel,
    required int workoutDaysPerWeek,
    String? injuriesOrNotes,
  }) async {
    final json = await _api.putJson(
      '/fitness/profile',
      body: {
        'weight_kg': weightKg.toStringAsFixed(2),
        'height_cm': heightCm.toStringAsFixed(2),
        'age': ?age,
        'fitness_goal': fitnessGoal,
        'experience_level': experienceLevel,
        'workout_days_per_week': workoutDaysPerWeek,
        if (injuriesOrNotes != null && injuriesOrNotes.trim().isNotEmpty)
          'injuries_or_notes': injuriesOrNotes.trim(),
      },
    );
    return BodyProfileModel.fromJson(json);
  }

  Future<FitnessRecommendationModel> getRecommendations() async {
    final json = await _api.getJson('/fitness/recommendations');
    return FitnessRecommendationModel.fromJson(json);
  }

  Future<PaginatedResponse<WorkoutLogModel>> listWorkouts() async {
    final json = await _api.getJson('/fitness/workouts', query: {'page_size': '40'});
    return PaginatedResponse.fromJson(json, WorkoutLogModel.fromJson);
  }

  Future<WorkoutLogModel> logWorkout({
    required String workoutType,
    required String muscleGroups,
    required String exercisesSummary,
    required int durationMinutes,
    int? caloriesBurned,
    String? notes,
  }) async {
    final json = await _api.postJson(
      '/fitness/workouts',
      body: {
        'workout_type': workoutType.trim(),
        'muscle_groups': muscleGroups.trim(),
        'exercises_summary': exercisesSummary.trim(),
        'duration_minutes': durationMinutes,
        'calories_burned': ?caloriesBurned,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return WorkoutLogModel.fromJson(json);
  }

  Future<void> deleteWorkout(int logId) => _api.deleteJson('/fitness/workouts/$logId');

  // --- Club Shop ---

  Future<PaginatedResponse<StoreProductModel>> listShopProducts({String? category}) async {
    final json = await _api.getJson(
      '/store/products',
      query: {'category': category, 'page_size': '100'},
    );
    return PaginatedResponse.fromJson(json, StoreProductModel.fromJson);
  }

  Future<PaginatedResponse<StoreOrderModel>> listMyOrders() async {
    final json = await _api.getJson('/store/orders', query: {'page_size': '40'});
    return PaginatedResponse.fromJson(json, StoreOrderModel.fromJson);
  }

  Future<StoreOrderModel> placeOrder({
    required int productId,
    required int quantity,
    required String paymentMethod,
    String? notes,
  }) async {
    final json = await _api.postJson(
      '/store/orders',
      body: {
        'product_id': productId,
        'quantity': quantity,
        'payment_method': paymentMethod,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return StoreOrderModel.fromJson(json);
  }

  // --- Club Trainers & Bookings ---

  Future<PaginatedResponse<TrainerModel>> listClubTrainers() async {
    final json = await _api.getJson('/trainers', query: {'page_size': '50'});
    return PaginatedResponse.fromJson(json, TrainerModel.fromJson);
  }

  Future<PaginatedResponse<TrainerBookingModel>> listMyBookings() async {
    final json = await _api.getJson('/trainers/bookings', query: {'page_size': '40'});
    return PaginatedResponse.fromJson(json, TrainerBookingModel.fromJson);
  }

  Future<TrainerBookingModel> bookTrainer({
    required int trainerId,
    required String sessionDate,
    required String startTime,
    int durationMinutes = 60,
    String? goalNotes,
  }) async {
    final json = await _api.postJson(
      '/trainers/bookings',
      body: {
        'trainer_id': trainerId,
        'session_date': sessionDate,
        'start_time': startTime,
        'duration_minutes': durationMinutes,
        if (goalNotes != null && goalNotes.trim().isNotEmpty) 'goal_notes': goalNotes.trim(),
      },
    );
    return TrainerBookingModel.fromJson(json);
  }

  Future<TrainerBookingModel> cancelBooking(int bookingId) async {
    final json = await _api.patchJson(
      '/trainers/bookings/$bookingId',
      body: {'status': 'cancelled'},
    );
    return TrainerBookingModel.fromJson(json);
  }
}
