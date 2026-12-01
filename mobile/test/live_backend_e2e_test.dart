import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymgrid_mobile/data/models/auth_models.dart';
import 'package:gymgrid_mobile/data/models/common_models.dart';
import 'package:gymgrid_mobile/data/repositories/admin_repository.dart';
import 'package:gymgrid_mobile/data/repositories/auth_repository.dart';
import 'package:gymgrid_mobile/data/repositories/member_repository.dart';
import 'package:gymgrid_mobile/data/repositories/trainer_repository.dart';
import 'package:gymgrid_mobile/data/services/api_client.dart';
import 'package:gymgrid_mobile/data/services/token_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

const String _liveBaseUrl = 'http://127.0.0.1:8001/api/v1';

class _MemStore implements KeyValueStore {
  final Map<String, String> _sec = {};
  final Map<String, String> _pref = {};

  @override
  Future<void> deletePref(String key) async => _pref.remove(key);

  @override
  Future<void> deleteSecure(String key) async => _sec.remove(key);

  @override
  Future<String?> readPref(String key) async => _pref[key];

  @override
  Future<String?> readSecure(String key) async => _sec[key];

  @override
  Future<void> writePref(String key, String value) async => _pref[key] = value;

  @override
  Future<void> writeSecure(String key, String value) async => _sec[key] = value;
}

class _LiveClientBundle {
  _LiveClientBundle({
    required this.storage,
    required this.api,
    required this.auth,
    required this.admin,
    required this.member,
    required this.trainer,
  });

  final TokenStorage storage;
  final ApiClient api;
  final AuthRepository auth;
  final AdminRepository admin;
  final MemberRepository member;
  final TrainerRepository trainer;
}

_LiveClientBundle _makeBundle({void Function()? onExpired}) {
  final storage = TokenStorage(store: _MemStore());
  final api = ApiClient(
    tokenStorage: storage,
    httpClient: IOClient(HttpClient()),
    initialBaseUrl: _liveBaseUrl,
    onSessionExpired: onExpired,
  );
  return _LiveClientBundle(
    storage: storage,
    api: api,
    auth: AuthRepository(apiClient: api, tokenStorage: storage),
    admin: AdminRepository(apiClient: api),
    member: MemberRepository(apiClient: api),
    trainer: TrainerRepository(apiClient: api),
  );
}

void main() {
  setUpAll(() {
    HttpOverrides.global = null;
  });

  group('Live FastAPI + Supabase Backend Connectivity', () {
    test(
      'Health check and seeded Admin / Member / Trainer read flows succeed',
      () async {
      final res = await http.get(Uri.parse('$_liveBaseUrl/health'));
      expect(res.statusCode, 200);
      final health = jsonDecode(res.body) as Map<String, dynamic>;
      expect(health['status'], 'ok');
      expect(health['database'], 'connected');

      // 1. Seeded Gym Admin
      final adminBundle = _makeBundle();
      final adminUser = await adminBundle.auth.login(
        usernameOrEmail: 'admin_ironpeak',
        password: 'GymAdmin123!',
      );
      expect(adminUser.role, UserRole.gymAdmin);
      expect(adminUser.gymId, isNotNull);

      final gym = await adminBundle.admin.getMyGym();
      expect(gym, isNotNull);
      expect(gym!.name, 'Iron Peak Fitness');

      final stats = await adminBundle.admin.getDashboardStats();
      expect(stats.totalMembers, greaterThanOrEqualTo(3));
      expect(stats.totalPlans, greaterThanOrEqualTo(3));

      final members = await adminBundle.admin.listMembers();
      expect(members.items, isNotEmpty);

      final plans = await adminBundle.admin.listPlans();
      expect(plans.items, isNotEmpty);

      final lockers = await adminBundle.admin.listLockers();
      expect(lockers.items, isNotEmpty);

      final attendanceSummary = await adminBundle.admin.getAttendanceSummary();
      expect(attendanceSummary.totalVisits, greaterThanOrEqualTo(0));

      final payments = await adminBundle.admin.listPayments();
      expect(payments.items, isNotEmpty);

      final products = await adminBundle.admin.listStoreProducts();
      expect(products.items, isNotEmpty);

      final report = await adminBundle.admin.getMonthlyReport();
      expect(report.months, isNotEmpty);

      final csv = await adminBundle.admin.exportRevenueCsv();
      expect(utf8.decode(csv), contains('Month,Currency'));

      final pdf = await adminBundle.admin.downloadReceiptPdf(payments.items.first.id);
      expect(utf8.decode(pdf.sublist(0, 4)), '%PDF');

      // 2. Seeded Member
      final memberBundle = _makeBundle();
      final memUser = await memberBundle.auth.login(
        usernameOrEmail: 'alex_member',
        password: 'Member123!',
      );
      expect(memUser.role, UserRole.member);

      final selfProfile = await memberBundle.member.getMyProfile();
      expect(selfProfile.member, isNotNull);
      expect(selfProfile.member!.gymName, 'Iron Peak Fitness');

      final clubPlans = await memberBundle.member.getMyGymPlans();
      expect(clubPlans.every((p) => p.gymId == selfProfile.member!.gymId), isTrue);

      final memLocker = await memberBundle.member.getMyLocker();
      expect(memLocker, isNotNull);

      final memRec = await memberBundle.member.getRecommendations();
      expect(memRec.todaysFocus.title, isNotEmpty);

      final clubTrainers = await memberBundle.member.listClubTrainers();
      expect(clubTrainers.items, isNotEmpty);

      // 3. Seeded Trainer
      final trainerBundle = _makeBundle();
      final trainerUser = await trainerBundle.auth.login(
        usernameOrEmail: 'coach_marcus',
        password: 'Trainer123!',
      );
      expect(trainerUser.role, UserRole.trainer);

      final portal = await trainerBundle.trainer.getPortal();
      expect(portal.trainer.gymName, 'Iron Peak Fitness');

      final assigned = await trainerBundle.trainer.listAssignedMembers();
      expect(assigned.items, isNotEmpty);

      final progress = await trainerBundle.trainer.getMemberProgress(assigned.items.first.id);
      expect(progress.memberId, assigned.items.first.id);

      final bookings = await trainerBundle.trainer.listBookings();
      expect(bookings.items, isNotEmpty);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('Full Admin -> Member -> Trainer E2E CRUD, isolation, token refresh & cleanup', () async {
      final ts = DateTime.now().millisecondsSinceEpoch;
      final suffix = '$ts'.substring('$ts'.length - 6);
      final adminBundle = _makeBundle();

      int? createdGymId;
      int? monthlyPlanId;
      int? annualPlanId;
      int? lockerId;
      final bulkLockerIds = <int>[];
      int? trainerId;
      int? memberId;
      int? productId;
      int? expenseId;

      try {
        // 1. Register new Gym Admin (starts with gymId == null)
        final admin = await adminBundle.auth.registerGymAdmin(
          username: 'e2e_admin_$suffix',
          email: 'e2e_admin_$suffix@gymgrid.example.com',
          password: 'Password123!',
          firstName: 'E2E',
          lastName: 'Owner',
          phone: '+1-555-9001',
        );
        expect(admin.role, UserRole.gymAdmin);
        expect(admin.gymId, isNull);
        expect(await adminBundle.admin.getMyGym(), isNull);

        // 2. Directly create 1 gym with PKR currency
        final gym = await adminBundle.admin.createGym(
          name: 'E2E Test Club $suffix',
          address: '77 Verification Rd',
          contactNumber: '+92-300-1234567',
          currency: 'PKR',
        );
        createdGymId = gym.id;
        expect(gym.currency, 'PKR');

        final refreshedAdmin = await adminBundle.auth.fetchMe();
        expect(refreshedAdmin.gymId, gym.id);

        // 3. Enforce single-gym limit (409 on 2nd gym)
        await expectLater(
          adminBundle.admin.createGym(
            name: 'Second Disallowed Club $suffix',
            address: '99 Block Ave',
            contactNumber: '+92-300-0000000',
            currency: 'USD',
          ),
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'statusCode', 409),
          ),
        );

        await adminBundle.admin.updateGym(gym.id, name: 'E2E Test Club $suffix Updated');

        // 4. Plans, Lockers, Trainer, Member
        final monthly = await adminBundle.admin.createPlan(
          name: 'Monthly PKR $suffix',
          price: 5500,
          durationInDays: 30,
          description: 'Full access',
        );
        monthlyPlanId = monthly.id;
        await adminBundle.admin.updatePlan(monthly.id, isActive: false);
        await adminBundle.admin.updatePlan(monthly.id, isActive: true);

        final annual = await adminBundle.admin.createPlan(
          name: 'Annual PKR $suffix',
          price: 55000,
          durationInDays: 365,
        );
        annualPlanId = annual.id;

        final singleLocker = await adminBundle.admin.createLocker('E2E-1');
        lockerId = singleLocker.id;

        final bulkMsg = await adminBundle.admin.bulkCreateLockers(
          count: 2,
          prefix: 'BK-',
          startNumber: 1,
          zeroPad: 2,
        );
        expect(bulkMsg.toLowerCase(), contains('locker'));
        final allLockers = await adminBundle.admin.listLockers();
        for (final l in allLockers.items) {
          if (l.id != lockerId) bulkLockerIds.add(l.id);
        }
        expect(bulkLockerIds.length, 2);

        final trainer = await adminBundle.admin.createTrainer(
          username: 'e2e_tr_$suffix',
          email: 'e2e_tr_$suffix@gymgrid.example.com',
          password: 'Password123!',
          firstName: 'Coach',
          lastName: 'Zain',
          specialty: 'Powerlifting',
          hourlyRate: 3000,
        );
        trainerId = trainer.id;

        final member = await adminBundle.admin.createMember(
          username: 'e2e_mem_$suffix',
          email: 'e2e_mem_$suffix@gymgrid.example.com',
          password: 'Password123!',
          firstName: 'Tariq',
          lastName: 'Ali',
          membershipPlanId: monthly.id,
          lockerId: singleLocker.id,
          assignedTrainerId: trainer.id,
          paymentMethod: 'cash',
          paymentStatus: 'paid',
        );
        memberId = member.id;
        expect(member.gymId, gym.id);
        expect(member.gymCurrency, 'PKR');
        expect(member.qrPayload, 'GYMGRID:MEMBER:${member.id}:${gym.id}');

        // 5. Attendance Check-In & Check-Out
        final checkIn = await adminBundle.admin.checkInMember(member.id);
        expect(checkIn.checkOutAt, isNull);
        final sumOpen = await adminBundle.admin.getAttendanceSummary();
        expect(sumOpen.currentlyCheckedIn, 1);

        final checkOut = await adminBundle.admin.checkOutRecord(checkIn.id);
        expect(checkOut.checkOutAt, isNotNull);

        // 6. Store Product + Walk-in/Member Order + Restock + Confirm Order
        final product = await adminBundle.admin.createStoreProduct(
          name: 'Isolate Shake $suffix',
          category: 'supplement',
          price: 850,
          stockQuantity: 10,
        );
        productId = product.id;

        final restocked = await adminBundle.admin.updateStoreProduct(
          product.id,
          stockQuantity: 15,
        );
        expect(restocked.stockQuantity, 15);

        final pendingOrder = await adminBundle.admin.createStoreOrder(
          productId: product.id,
          quantity: 1,
          memberId: member.id,
          paymentMethod: 'cash',
          status: 'pending',
        );
        final paidOrder = await adminBundle.admin.updateStoreOrderStatus(pendingOrder.id, 'paid');
        expect(paidOrder.status, 'paid');

        // 7. Member Portal + Single-Gym Lock + Plan Change + Workouts + Shop + Bookings
        final memBundle = _makeBundle();
        await memBundle.auth.login(
          usernameOrEmail: 'e2e_mem_$suffix',
          password: 'Password123!',
        );

        final memPlans = await memBundle.member.getMyGymPlans();
        expect(memPlans.length, 2);
        expect(memPlans.every((p) => p.gymId == gym.id), isTrue);

        // Member cannot create gyms or switch gyms
        await expectLater(
          memBundle.admin.createGym(
            name: 'Forbidden',
            address: 'No',
            contactNumber: '00000',
            currency: 'USD',
          ),
          throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 403)),
        );

        // Change plan -> creates pending payment -> Admin confirms
        await memBundle.member.changePlan(
          membershipPlanId: annual.id,
          paymentMethod: 'card',
        );
        final memPayments = await memBundle.member.getMyPayments();
        final pendingPlanPayment = memPayments.items.firstWhere((p) => p.status == 'pending');
        final confirmedPay = await adminBundle.admin.updatePaymentStatus(
          pendingPlanPayment.id,
          'paid',
        );
        expect(confirmedPay.status, 'paid');

        final receiptBytes = await memBundle.member.downloadReceiptPdf(confirmedPay.id);
        expect(utf8.decode(receiptBytes.sublist(0, 4)), '%PDF');

        // Fitness Profile, AI Coach & Workouts
        final savedProfile = await memBundle.member.saveBodyProfile(
          weightKg: 74.0,
          heightCm: 178.0,
          age: 25,
          fitnessGoal: 'muscle_gain',
          experienceLevel: 'intermediate',
          workoutDaysPerWeek: 4,
        );
        expect(savedProfile.bmi, greaterThan(15));

        final rec = await memBundle.member.getRecommendations();
        expect(rec.dailyCalorieTarget, greaterThan(1500));

        final workout = await memBundle.member.logWorkout(
          workoutType: 'Push Day',
          muscleGroups: 'Chest, Shoulders',
          exercisesSummary: 'Bench Press 4x8',
          durationMinutes: 45,
          caloriesBurned: 310,
        );
        final fitDash = await memBundle.member.getFitnessProfile();
        expect(fitDash.stats.totalWorkouts, 1);
        await memBundle.member.deleteWorkout(workout.id);

        // Club Shop Order as Member
        final memOrder = await memBundle.member.placeOrder(
          productId: product.id,
          quantity: 1,
          paymentMethod: 'card',
        );
        expect(memOrder.productId, product.id);
        final myOrders = await memBundle.member.listMyOrders();
        expect(myOrders.items, isNotEmpty);

        // Book Trainer as Member
        final sessionDate = DateTime.now().add(const Duration(days: 3)).toIso8601String().split('T').first;
        final booking = await memBundle.member.bookTrainer(
          trainerId: trainer.id,
          sessionDate: sessionDate,
          startTime: '11:00',
          durationMinutes: 60,
          goalNotes: 'Squat technique check',
        );
        expect(booking.status, 'pending');

        // 8. Trainer Portal + Availability Slot + Progress + Booking Confirmation
        final trBundle = _makeBundle();
        await trBundle.auth.login(
          usernameOrEmail: 'e2e_tr_$suffix',
          password: 'Password123!',
        );
        final trPortal = await trBundle.trainer.getPortal();
        expect(trPortal.pendingBookingsCount, 1);

        final toggledOff = await trBundle.trainer.setBookableStatus(trainer.id, false);
        expect(toggledOff.isAvailableForBooking, isFalse);
        await trBundle.trainer.setBookableStatus(trainer.id, true);

        final extraSlot = await trBundle.trainer.addAvailabilitySlot(
          trainerId: trainer.id,
          dayOfWeek: 6,
          startTime: '09:00',
          endTime: '12:00',
        );
        await trBundle.trainer.deleteAvailabilitySlot(extraSlot.id);

        final trProgress = await trBundle.trainer.getMemberProgress(member.id);
        expect(trProgress.memberId, member.id);

        final confirmedBooking = await trBundle.trainer.updateBookingStatus(
          booking.id,
          status: 'confirmed',
          trainerNotes: 'Confirmed! See you in rack 2.',
        );
        expect(confirmedBooking.status, 'confirmed');

        // 9. Expenses, Reports, Reminders & Audits
        final expense = await adminBundle.admin.createExpense(
          title: 'Equipment Polish $suffix',
          category: 'maintenance',
          amount: 1200,
        );
        expenseId = expense.id;
        final monthlyReport = await adminBundle.admin.getMonthlyReport();
        expect(monthlyReport.currency, 'PKR');
        await adminBundle.admin.deleteExpense(expense.id);
        expenseId = null;

        final sweep = await adminBundle.admin.runReminderSweep();
        expect(sweep.containsKey('expiring_flagged'), isTrue);

        final audits = await adminBundle.admin.listAuditLogs();
        expect(audits.items, isNotEmpty);

        final notifs = await adminBundle.admin.getNotifications();
        if (notifs.items.isNotEmpty) {
          await adminBundle.admin.markNotificationsRead();
        }

        // 10. Automatic 401 -> Refresh Token flow + Profile Update + Password Change + Logout
        await adminBundle.storage.saveTokens(
          accessToken: 'corrupted.expired.token',
          refreshToken: (await adminBundle.storage.getRefreshToken())!,
        );
        final autoRefreshedMe = await adminBundle.auth.fetchMe();
        expect(autoRefreshedMe.username, 'e2e_admin_$suffix');

        final updatedMe = await adminBundle.auth.updateProfile(firstName: 'E2EVerified');
        expect(updatedMe.firstName, 'E2EVerified');

        await trBundle.auth.changePassword(
          currentPassword: 'Password123!',
          newPassword: 'Password456!',
        );
        await expectLater(
          trBundle.auth.login(usernameOrEmail: 'e2e_tr_$suffix', password: 'Password123!'),
          throwsA(isA<ApiException>()),
        );
        await trBundle.auth.login(usernameOrEmail: 'e2e_tr_$suffix', password: 'Password456!');
        await trBundle.auth.logout();
      } finally {
        // Best-effort cleanup of disposable records created during test
        if (expenseId != null) {
          try {
            await adminBundle.admin.deleteExpense(expenseId);
          } catch (_) {}
        }
        if (memberId != null) {
          try {
            await adminBundle.admin.deleteMember(memberId);
          } catch (_) {}
        }
        if (trainerId != null) {
          try {
            await adminBundle.admin.deleteTrainer(trainerId);
          } catch (_) {}
        }
        if (lockerId != null) {
          try {
            await adminBundle.admin.deleteLocker(lockerId);
          } catch (_) {}
        }
        for (final lid in bulkLockerIds) {
          try {
            await adminBundle.admin.deleteLocker(lid);
          } catch (_) {}
        }
        if (monthlyPlanId != null) {
          try {
            await adminBundle.admin.deletePlan(monthlyPlanId);
          } catch (_) {}
        }
        if (annualPlanId != null) {
          try {
            await adminBundle.admin.deletePlan(annualPlanId);
          } catch (_) {}
        }
        if (productId != null) {
          try {
            await adminBundle.api.deleteJson('/store/products/$productId');
          } catch (_) {}
        }
        if (createdGymId != null) {
          try {
            await adminBundle.api.deleteJson('/gyms/$createdGymId');
          } catch (_) {}
        }
      }
    }, timeout: const Timeout(Duration(minutes: 4)));
  });
}
