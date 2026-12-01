import '../models/coaching_models.dart';
import '../models/common_models.dart';
import '../models/member_models.dart';
import '../models/operations_models.dart';
import '../services/api_client.dart';

class TrainerRepository {
  TrainerRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<TrainerPortalModel> getPortal() async {
    final json = await _api.getJson('/trainers/me');
    return TrainerPortalModel.fromJson(json);
  }

  Future<InAppNotificationsResponse> getNotifications() async {
    final json = await _api.getJson('/trainers/me/notifications', query: {'limit': '30'});
    return InAppNotificationsResponse.fromJson(json);
  }

  Future<void> markNotificationsRead([int? notificationId]) async {
    await _api.postJson(
      '/trainers/me/notifications/read',
      body: notificationId == null ? null : {'notification_id': notificationId},
    );
  }

  Future<PaginatedResponse<MemberModel>> listAssignedMembers() async {
    final json = await _api.getJson('/trainers/members', query: {'page_size': '50'});
    return PaginatedResponse.fromJson(json, MemberModel.fromJson);
  }

  Future<TrainerMemberProgressModel> getMemberProgress(int memberId) async {
    final json = await _api.getJson('/trainers/members/$memberId/progress');
    return TrainerMemberProgressModel.fromJson(json);
  }

  Future<PaginatedResponse<TrainerBookingModel>> listBookings({String? status}) async {
    final json = await _api.getJson(
      '/trainers/bookings',
      query: {'status': status, 'page_size': '50'},
    );
    return PaginatedResponse.fromJson(json, TrainerBookingModel.fromJson);
  }

  Future<TrainerBookingModel> updateBookingStatus(
    int bookingId, {
    required String status,
    String? trainerNotes,
  }) async {
    final json = await _api.patchJson(
      '/trainers/bookings/$bookingId',
      body: {
        'status': status,
        if (trainerNotes != null && trainerNotes.trim().isNotEmpty)
          'trainer_notes': trainerNotes.trim(),
      },
    );
    return TrainerBookingModel.fromJson(json);
  }

  Future<TrainerModel> setBookableStatus(int trainerId, bool isAvailable) async {
    final json = await _api.patchJson(
      '/trainers/$trainerId',
      body: {'is_available_for_booking': isAvailable},
    );
    return TrainerModel.fromJson(json);
  }

  Future<TrainerAvailabilityModel> addAvailabilitySlot({
    required int trainerId,
    required int dayOfWeek,
    required String startTime,
    required String endTime,
  }) async {
    final json = await _api.postJson(
      '/trainers/$trainerId/availability',
      body: {
        'day_of_week': dayOfWeek,
        'start_time': startTime,
        'end_time': endTime,
        'is_active': true,
      },
    );
    return TrainerAvailabilityModel.fromJson(json);
  }

  Future<void> deleteAvailabilitySlot(int slotId) =>
      _api.deleteJson('/trainers/availability/$slotId');
}
