import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymgrid_mobile/app.dart';
import 'package:gymgrid_mobile/core/app_state.dart';
import 'package:gymgrid_mobile/data/repositories/admin_repository.dart';
import 'package:gymgrid_mobile/data/repositories/auth_repository.dart';
import 'package:gymgrid_mobile/data/repositories/member_repository.dart';
import 'package:gymgrid_mobile/data/repositories/trainer_repository.dart';
import 'package:gymgrid_mobile/data/services/api_client.dart';
import 'package:gymgrid_mobile/data/services/token_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

class _MemKV implements KeyValueStore {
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

Future<void> _loadRealFonts() async {
  const fontDir = r'C:\Users\David\develop\flutter\bin\cache\artifacts\material_fonts';
  for (final family in ['Roboto', 'FlutterTest', 'monospace']) {
    final loader = FontLoader(family);
    for (final name in [
      'roboto-regular.ttf',
      'roboto-medium.ttf',
      'roboto-bold.ttf',
      'roboto-black.ttf',
      'roboto-light.ttf',
      'roboto-italic.ttf',
    ]) {
      final file = File('$fontDir\\$name');
      if (file.existsSync()) {
        loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      }
    }
    await loader.load();
  }

  final icons = FontLoader('MaterialIcons');
  final iconFile = File('$fontDir\\materialicons-regular.otf');
  if (iconFile.existsSync()) {
    icons.addFont(Future.value(ByteData.sublistView(iconFile.readAsBytesSync())));
  }
  await icons.load();
}

Map<String, dynamic> _page(List<Map<String, dynamic>> items) => {
      'items': items,
      'total': items.length,
      'page': 1,
      'page_size': 30,
      'total_pages': 1,
    };

AppDependencies _buildDeps(MockClient client) {
  final storage = TokenStorage(store: _MemKV());
  late final SessionController session;
  final apiClient = ApiClient(
    tokenStorage: storage,
    httpClient: client,
    initialBaseUrl: 'http://192.168.18.36:8001/api/v1',
    onSessionExpired: () => session.handleSessionExpired(),
  );
  final authRepo = AuthRepository(apiClient: apiClient, tokenStorage: storage);
  session = SessionController(
    authRepository: authRepo,
    tokenStorage: storage,
    apiClient: apiClient,
  );
  return AppDependencies(
    tokenStorage: storage,
    apiClient: apiClient,
    authRepository: authRepo,
    adminRepository: AdminRepository(apiClient: apiClient),
    memberRepository: MemberRepository(apiClient: apiClient),
    trainerRepository: TrainerRepository(apiClient: apiClient),
    session: session,
  );
}

Future<void> _snap(WidgetTester tester, GlobalKey key, String outDir, String filename) async {
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.5);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$outDir\\$filename').writeAsBytes(byteData!.buffer.asUint8List());
  });
}

MockClient _richMockClient(String role, {bool adminNoGym = false}) {
  return MockClient((req) async {
    final p = req.url.path;
    if (p.endsWith('/auth/me')) {
      if (role == 'gym_admin') {
        return http.Response(
          jsonEncode({
            'id': 2, 'username': 'admin_ironpeak', 'email': 'admin@ironpeak.fit',
            'first_name': 'Sam', 'last_name': 'Vance', 'full_name': 'Sam Vance',
            'role': 'gym_admin', 'phone': '+1-555-0142', 'address': '420 Summit Ave, Downtown',
            'is_active': true, 'gym_id': adminNoGym ? null : 1,
          }),
          200,
        );
      }
      if (role == 'member') {
        return http.Response(
          jsonEncode({
            'id': 7, 'username': 'alex_member', 'email': 'alex@ironpeak.fit',
            'first_name': 'Alex', 'last_name': 'Rivera', 'full_name': 'Alex Rivera',
            'role': 'member', 'phone': '+1-555-0199', 'address': '12 Oak Street',
            'is_active': true, 'gym_id': 1, 'member_id': 12,
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode({
          'id': 5, 'username': 'coach_marcus', 'email': 'marcus@ironpeak.fit',
          'first_name': 'Marcus', 'last_name': 'Vance', 'full_name': 'Marcus Vance',
          'role': 'trainer', 'phone': '+1-555-0401', 'address': '420 Summit Ave',
          'is_active': true, 'gym_id': 1,
        }),
        200,
      );
    }
    if (p.endsWith('/notifications')) {
      return http.Response(jsonEncode({'unread_count': 2, 'items': []}), 200);
    }
    if (p.endsWith('/gyms')) {
      return http.Response(
        jsonEncode(_page([
          {
            'id': 1, 'name': 'Iron Peak Fitness', 'address': '420 Summit Ave, Downtown',
            'contact_number': '+1-555-0142', 'currency': 'USD', 'is_active': true,
          }
        ])),
        200,
      );
    }
    if (p.endsWith('/dashboard/stats')) {
      return http.Response(
        jsonEncode({
          'total_members': 28, 'active_members': 24, 'inactive_members': 4,
          'pending_activation_count': 1, 'expiring_soon': 2, 'expired_members': 1,
          'currency': 'USD', 'revenue_this_month': '3420.00', 'pending_payments_count': 2,
          'pending_payments_amount': '118.00', 'unpaid_or_overdue_count': 2,
          'total_lockers': 24, 'available_lockers': 8, 'occupied_lockers': 16, 'total_plans': 4,
        }),
        200,
      );
    }
    if (p.endsWith('/member/me/attendance')) {
      return http.Response(
        jsonEncode(_page([
          {'id': 21, 'member_id': 12, 'gym_id': 1, 'member_name': 'Alex Rivera', 'member_email': 'alex@ironpeak.fit', 'check_in_at': '2026-11-28T07:30:00Z'},
          {'id': 20, 'member_id': 12, 'gym_id': 1, 'member_name': 'Alex Rivera', 'member_email': 'alex@ironpeak.fit', 'check_in_at': '2026-11-26T17:15:00Z', 'check_out_at': '2026-11-26T18:30:00Z'},
        ])),
        200,
      );
    }
    if (p.endsWith('/member/me/payments')) {
      return http.Response(
        jsonEncode(_page([
          {'id': 88, 'member_id': 12, 'gym_id': 1, 'gym_currency': 'USD', 'amount': '59.00', 'payment_method': 'card', 'payment_date': '2026-11-10T10:00:00Z', 'status': 'paid', 'is_overdue': false, 'notes': 'Monthly Pro Renewal'},
        ])),
        200,
      );
    }
    if (p.endsWith('/attendance/summary')) {
      return http.Response(jsonEncode({'total_visits': 14, 'currently_checked_in': 5, 'completed_sessions': 9}), 200);
    }
    if (p.endsWith('/attendance')) {
      return http.Response(
        jsonEncode(_page([
          {'id': 101, 'member_id': 12, 'gym_id': 1, 'member_name': 'Alex Rivera', 'member_email': 'alex@ironpeak.fit', 'check_in_at': '2026-11-28T07:30:00Z'},
          {'id': 102, 'member_id': 13, 'gym_id': 1, 'member_name': 'Sara Chen', 'member_email': 'sara@ironpeak.fit', 'check_in_at': '2026-11-28T08:15:00Z'},
          {'id': 103, 'member_id': 14, 'gym_id': 1, 'member_name': 'Jordan Patel', 'member_email': 'jordan@ironpeak.fit', 'check_in_at': '2026-11-28T06:00:00Z', 'check_out_at': '2026-11-28T07:10:00Z'},
        ])),
        200,
      );
    }
    if (p.endsWith('/members/12')) {
      return http.Response(
        jsonEncode({
          'id': 12, 'user_id': 7, 'gym_id': 1, 'gym_name': 'Iron Peak Fitness', 'gym_currency': 'USD',
          'username': 'alex_member', 'email': 'alex@ironpeak.fit', 'first_name': 'Alex', 'last_name': 'Rivera',
          'full_name': 'Alex Rivera', 'phone': '+1-555-0199', 'address': '12 Oak St',
          'membership_plan_id': 2, 'membership_plan_name': 'Monthly Pro',
          'start_date': '2026-11-01', 'end_date': '2026-12-01', 'is_active': true, 'is_expired': false,
          'is_overdue': false, 'days_remaining': 14, 'locker_id': 4, 'locker_number': 'IP-04',
          'assigned_trainer_id': 3, 'assigned_trainer_name': 'Marcus Vance', 'assigned_trainer_specialty': 'Strength & Hypertrophy',
          'payments': [
            {'id': 88, 'member_id': 12, 'gym_id': 1, 'gym_currency': 'USD', 'amount': '59.00', 'payment_method': 'card', 'payment_date': '2026-11-01T10:00:00Z', 'status': 'paid', 'is_overdue': false},
            {'id': 91, 'member_id': 12, 'gym_id': 1, 'gym_currency': 'USD', 'amount': '59.00', 'payment_method': 'cash', 'payment_date': '2026-11-28T09:00:00Z', 'status': 'pending', 'is_overdue': false},
          ],
        }),
        200,
      );
    }
    if (p.endsWith('/members')) {
      return http.Response(
        jsonEncode(_page([
          {'id': 12, 'user_id': 7, 'gym_id': 1, 'gym_name': 'Iron Peak Fitness', 'gym_currency': 'USD', 'username': 'alex_member', 'email': 'alex@ironpeak.fit', 'first_name': 'Alex', 'last_name': 'Rivera', 'full_name': 'Alex Rivera', 'membership_plan_name': 'Monthly Pro', 'locker_number': 'IP-04', 'assigned_trainer_name': 'Marcus Vance', 'is_active': true, 'is_expired': false, 'is_overdue': false, 'days_remaining': 14},
          {'id': 13, 'user_id': 8, 'gym_id': 1, 'gym_name': 'Iron Peak Fitness', 'gym_currency': 'USD', 'username': 'sara_chen', 'email': 'sara@ironpeak.fit', 'first_name': 'Sara', 'last_name': 'Chen', 'full_name': 'Sara Chen', 'membership_plan_name': 'Annual Elite', 'locker_number': 'IP-09', 'assigned_trainer_name': 'Maya Lin', 'is_active': true, 'is_expired': false, 'is_overdue': false, 'days_remaining': 240},
          {'id': 14, 'user_id': 9, 'gym_id': 1, 'gym_name': 'Iron Peak Fitness', 'gym_currency': 'USD', 'username': 'jordan_p', 'email': 'jordan@ironpeak.fit', 'first_name': 'Jordan', 'last_name': 'Patel', 'full_name': 'Jordan Patel', 'membership_plan_name': 'Monthly Pro', 'is_active': true, 'is_expired': false, 'is_overdue': false, 'days_remaining': 4},
          {'id': 15, 'user_id': 10, 'gym_id': 1, 'gym_name': 'Iron Peak Fitness', 'gym_currency': 'USD', 'username': 'priya_n', 'email': 'priya@ironpeak.fit', 'first_name': 'Priya', 'last_name': 'Nair', 'full_name': 'Priya Nair', 'membership_plan_name': 'Quarterly Transform', 'latest_payment_status': 'pending', 'is_active': false, 'is_expired': false, 'is_overdue': false},
        ])),
        200,
      );
    }
    if (p.endsWith('/plans')) {
      return http.Response(
        jsonEncode(_page([
          {'id': 1, 'gym_id': 1, 'gym_currency': 'USD', 'name': 'Day Pass', 'price': '12.00', 'duration_in_days': 1, 'description': 'Full floor & locker room single-day access.', 'is_active': true},
          {'id': 2, 'gym_id': 1, 'gym_currency': 'USD', 'name': 'Monthly Pro', 'price': '59.00', 'duration_in_days': 30, 'description': 'Unlimited gym floor, group classes & AI workout tracker.', 'is_active': true},
          {'id': 3, 'gym_id': 1, 'gym_currency': 'USD', 'name': 'Quarterly Transform', 'price': '159.00', 'duration_in_days': 90, 'description': 'Includes monthly InBody scan & 1 PT onboarding session.', 'is_active': true},
          {'id': 4, 'gym_id': 1, 'gym_currency': 'USD', 'name': 'Annual Elite', 'price': '549.00', 'duration_in_days': 365, 'description': 'Priority locker allocation, recovery lounge & guest passes.', 'is_active': true},
        ])),
        200,
      );
    }
    if (p.endsWith('/lockers')) {
      return http.Response(
        jsonEncode(_page([
          {'id': 1, 'gym_id': 1, 'locker_number': 'IP-01', 'is_available': true},
          {'id': 2, 'gym_id': 1, 'locker_number': 'IP-02', 'is_available': false, 'assigned_member_name': 'Sara Chen'},
          {'id': 3, 'gym_id': 1, 'locker_number': 'IP-03', 'is_available': true},
          {'id': 4, 'gym_id': 1, 'locker_number': 'IP-04', 'is_available': false, 'assigned_member_name': 'Alex Rivera'},
          {'id': 5, 'gym_id': 1, 'locker_number': 'IP-05', 'is_available': true},
          {'id': 6, 'gym_id': 1, 'locker_number': 'IP-06', 'is_available': false, 'assigned_member_name': 'Jordan Patel'},
        ])),
        200,
      );
    }
    if (p.endsWith('/payments')) {
      return http.Response(
        jsonEncode(_page([
          {'id': 88, 'member_id': 12, 'gym_id': 1, 'gym_currency': 'USD', 'member_name': 'Alex Rivera', 'amount': '59.00', 'payment_method': 'card', 'payment_date': '2026-11-27T10:00:00Z', 'status': 'paid', 'is_overdue': false},
          {'id': 89, 'member_id': 15, 'gym_id': 1, 'gym_currency': 'USD', 'member_name': 'Priya Nair', 'amount': '159.00', 'payment_method': 'cash', 'payment_date': '2026-11-28T09:15:00Z', 'status': 'pending', 'is_overdue': false},
          {'id': 90, 'member_id': 13, 'gym_id': 1, 'gym_currency': 'USD', 'member_name': 'Sara Chen', 'amount': '549.00', 'payment_method': 'bank', 'payment_date': '2026-11-20T14:30:00Z', 'status': 'paid', 'is_overdue': false},
        ])),
        200,
      );
    }
    if (p.endsWith('/payments/overdue')) {
      return http.Response(jsonEncode(_page([])), 200);
    }
    if (p.endsWith('/store/products')) {
      return http.Response(
        jsonEncode(_page([
          {'id': 1, 'gym_id': 1, 'gym_currency': 'USD', 'name': 'Whey Isolate Shake', 'category': 'supplement', 'price': '4.50', 'stock_quantity': 24, 'description': '28g grass-fed protein, zero added sugar.', 'is_active': true},
          {'id': 2, 'gym_id': 1, 'gym_currency': 'USD', 'name': 'Volt Electrolyte Fuel', 'category': 'drink', 'price': '3.50', 'stock_quantity': 18, 'description': 'Citrus hydration with sodium, potassium & magnesium.', 'is_active': true},
          {'id': 3, 'gym_id': 1, 'gym_currency': 'USD', 'name': 'Creatine Monohydrate 300g', 'category': 'supplement', 'price': '29.99', 'stock_quantity': 4, 'description': 'Micronized 5g servings for strength output.', 'is_active': true},
          {'id': 4, 'gym_id': 1, 'gym_currency': 'USD', 'name': 'Heavy Duty Wrist Wraps', 'category': 'gear', 'price': '19.00', 'stock_quantity': 11, 'description': 'Reinforced cotton elastic for heavy presses.', 'is_active': true},
        ])),
        200,
      );
    }
    if (p.endsWith('/store/orders')) {
      return http.Response(
        jsonEncode(_page([
          {'id': 12, 'gym_id': 1, 'gym_currency': 'USD', 'product_id': 1, 'product_name': 'Whey Isolate Shake', 'member_name': 'Alex Rivera', 'quantity': 2, 'total_amount': '9.00', 'payment_method': 'card', 'status': 'paid', 'purchased_at': '2026-11-28T09:30:00Z'},
        ])),
        200,
      );
    }
    if (p.endsWith('/reports/monthly')) {
      return http.Response(
        jsonEncode({
          'currency': 'USD',
          'months': [
            {'month': '2026-09', 'revenue_paid': '2890.00', 'expenses_total': '1120.00', 'net_profit': '1770.00'},
            {'month': '2026-10', 'revenue_paid': '3150.00', 'expenses_total': '1240.00', 'net_profit': '1910.00'},
            {'month': '2026-11', 'revenue_paid': '3420.00', 'expenses_total': '1050.00', 'net_profit': '2370.00'},
          ],
          'plans': [], 'total_revenue': '9460.00', 'membership_revenue': '8210.00', 'store_revenue': '1250.00',
          'total_pending': '277.00', 'total_expenses': '3410.00', 'net_profit': '6050.00',
          'total_members': 28, 'active_members': 24,
        }),
        200,
      );
    }
    if (p.endsWith('/reports/expenses')) {
      return http.Response(
        jsonEncode(_page([
          {'id': 1, 'gym_id': 1, 'gym_currency': 'USD', 'title': 'Studio Lease', 'category': 'rent', 'amount': '1800.00', 'expense_date': '2026-11-01'},
          {'id': 2, 'gym_id': 1, 'gym_currency': 'USD', 'title': 'Squat Rack Servicing', 'category': 'maintenance', 'amount': '240.00', 'expense_date': '2026-11-15'},
        ])),
        200,
      );
    }
    if (p.endsWith('/audit-logs')) {
      return http.Response(
        jsonEncode(_page([
          {'id': 1, 'actor_username': 'admin_ironpeak', 'entity_type': 'member', 'entity_id': 12, 'action': 'create', 'summary': 'Enrolled Alex Rivera on Monthly Pro', 'created_at': '2026-11-28T08:00:00Z'},
          {'id': 2, 'actor_username': 'admin_ironpeak', 'entity_type': 'locker', 'entity_id': 4, 'action': 'assign', 'summary': 'Assigned Locker IP-04 to Alex Rivera', 'created_at': '2026-11-28T08:05:00Z'},
          {'id': 3, 'actor_username': 'admin_ironpeak', 'entity_type': 'payment', 'entity_id': 88, 'action': 'confirm', 'summary': 'Confirmed card payment GG-PAY-88 (\$59.00)', 'created_at': '2026-11-28T08:12:00Z'},
        ])),
        200,
      );
    }
    if (p.endsWith('/member/me')) {
      return http.Response(
        jsonEncode({
          'user': {'id': 7, 'username': 'alex_member', 'email': 'alex@ironpeak.fit', 'first_name': 'Alex', 'last_name': 'Rivera', 'full_name': 'Alex Rivera', 'role': 'member', 'phone': '+1-555-0199', 'address': '12 Oak St', 'is_active': true, 'gym_id': 1, 'member_id': 12},
          'member': {
            'id': 12, 'user_id': 7, 'gym_id': 1, 'gym_name': 'Iron Peak Fitness', 'gym_currency': 'USD',
            'username': 'alex_member', 'email': 'alex@ironpeak.fit', 'first_name': 'Alex', 'last_name': 'Rivera', 'full_name': 'Alex Rivera',
            'membership_plan_id': 2, 'membership_plan_name': 'Monthly Pro', 'membership_plan_price': '59.00', 'membership_plan_duration_days': 30,
            'start_date': '2026-11-10', 'end_date': '2026-12-10', 'is_active': true, 'is_expired': false, 'is_overdue': false,
            'days_remaining': 12, 'locker_id': 4, 'locker_number': 'IP-04',
            'assigned_trainer_id': 3, 'assigned_trainer_name': 'Marcus Vance', 'assigned_trainer_specialty': 'Strength & Hypertrophy',
          },
        }),
        200,
      );
    }
    if (p.endsWith('/fitness/profile')) {
      return http.Response(
        jsonEncode({
          'profile': {'id': 1, 'member_id': 12, 'weight_kg': '75.0', 'height_cm': '180.0', 'age': 28, 'fitness_goal': 'muscle_gain', 'experience_level': 'intermediate', 'workout_days_per_week': 4, 'bmi': '23.1', 'bmi_category': 'Normal Weight'},
          'stats': {'workouts_this_week': 4, 'total_workouts': 18, 'current_streak_days': 6},
        }),
        200,
      );
    }
    if (p.endsWith('/fitness/recommendations')) {
      return http.Response(
        jsonEncode({
          'generated_by': 'ai', 'summary': 'Upper compound focus with controlled eccentric tempo.',
          'daily_calorie_target': 2600, 'protein_target_g': 170,
          'todays_focus': {'title': 'Upper Push Power', 'workout_type': 'Push Day', 'muscle_groups': 'Chest, Shoulders, Triceps', 'exercises_summary': 'Bench Press 4x8, Overhead Press 3x10, Incline DB Fly 3x12', 'duration_minutes': 50, 'estimated_calories': 360, 'rationale': 'Progressive overload week 3 targeting upper chest & anterior delts.'},
          'weekly_plan': [],
        }),
        200,
      );
    }
    if (p.endsWith('/fitness/workouts')) {
      return http.Response(
        jsonEncode(_page([
          {'id': 5, 'member_id': 12, 'gym_id': 1, 'workout_type': 'Lower Strength', 'muscle_groups': 'Quads, Hamstrings, Glutes', 'exercises_summary': 'Back Squat 4x6, Romanian Deadlift 3x10, Walking Lunges 3x12', 'duration_minutes': 55, 'calories_burned': 410, 'workout_date': '2026-11-27'},
          {'id': 4, 'member_id': 12, 'gym_id': 1, 'workout_type': 'Back & Biceps', 'muscle_groups': 'Lats, Mid-Back, Biceps', 'exercises_summary': 'Weighted Pullups 4x8, Barbell Row 4x8, Hammer Curls 3x12', 'duration_minutes': 45, 'calories_burned': 325, 'workout_date': '2026-11-25'},
        ])),
        200,
      );
    }
    if (p.endsWith('/trainers/me')) {
      return http.Response(
        jsonEncode({
          'trainer': {
            'id': 3, 'user_id': 5, 'gym_id': 1, 'gym_name': 'Iron Peak Fitness', 'gym_currency': 'USD',
            'username': 'coach_marcus', 'email': 'marcus@ironpeak.fit', 'first_name': 'Marcus', 'last_name': 'Vance', 'full_name': 'Marcus Vance',
            'specialty': 'Strength & Hypertrophy', 'hourly_rate': '55.00', 'experience_years': 7, 'is_available_for_booking': true, 'is_active': true, 'assigned_members_count': 6,
            'availabilities': [
              {'id': 1, 'trainer_id': 3, 'gym_id': 1, 'day_of_week': 0, 'start_time': '08:00', 'end_time': '12:00', 'is_active': true},
              {'id': 2, 'trainer_id': 3, 'gym_id': 1, 'day_of_week': 2, 'start_time': '14:00', 'end_time': '19:00', 'is_active': true},
              {'id': 3, 'trainer_id': 3, 'gym_id': 1, 'day_of_week': 4, 'start_time': '09:00', 'end_time': '15:00', 'is_active': true},
            ],
          },
          'assigned_members_count': 6, 'pending_bookings_count': 2, 'confirmed_bookings_count': 5,
        }),
        200,
      );
    }
    if (p.endsWith('/trainers/members')) {
      return http.Response(
        jsonEncode(_page([
          {'id': 12, 'user_id': 7, 'gym_id': 1, 'gym_name': 'Iron Peak Fitness', 'gym_currency': 'USD', 'username': 'alex_member', 'email': 'alex@ironpeak.fit', 'first_name': 'Alex', 'last_name': 'Rivera', 'full_name': 'Alex Rivera', 'membership_plan_name': 'Monthly Pro', 'is_active': true, 'is_expired': false, 'is_overdue': false},
          {'id': 13, 'user_id': 8, 'gym_id': 1, 'gym_name': 'Iron Peak Fitness', 'gym_currency': 'USD', 'username': 'sara_chen', 'email': 'sara@ironpeak.fit', 'first_name': 'Sara', 'last_name': 'Chen', 'full_name': 'Sara Chen', 'membership_plan_name': 'Annual Elite', 'is_active': true, 'is_expired': false, 'is_overdue': false},
        ])),
        200,
      );
    }
    if (p.endsWith('/trainers/bookings')) {
      return http.Response(
        jsonEncode(_page([
          {'id': 11, 'gym_id': 1, 'trainer_id': 3, 'trainer_name': 'Marcus Vance', 'trainer_specialty': 'Strength & Hypertrophy', 'member_id': 13, 'member_name': 'Sara Chen', 'member_email': 'sara@ironpeak.fit', 'session_date': '2026-11-30', 'start_time': '10:00', 'duration_minutes': 60, 'status': 'pending', 'goal_notes': 'Squat depth mechanics & bracing'},
          {'id': 12, 'gym_id': 1, 'trainer_id': 3, 'trainer_name': 'Marcus Vance', 'trainer_specialty': 'Strength & Hypertrophy', 'member_id': 12, 'member_name': 'Alex Rivera', 'member_email': 'alex@ironpeak.fit', 'session_date': '2026-12-01', 'start_time': '16:00', 'duration_minutes': 45, 'status': 'confirmed', 'goal_notes': 'Bench press bar path check', 'trainer_notes': 'Warm up rotator cuff 10 min prior.'},
        ])),
        200,
      );
    }
    if (p.endsWith('/trainers')) {
      return http.Response(
        jsonEncode(_page([
          {'id': 3, 'user_id': 5, 'gym_id': 1, 'gym_name': 'Iron Peak Fitness', 'gym_currency': 'USD', 'username': 'coach_marcus', 'email': 'marcus@ironpeak.fit', 'first_name': 'Marcus', 'last_name': 'Vance', 'full_name': 'Marcus Vance', 'specialty': 'Strength & Hypertrophy', 'hourly_rate': '55.00', 'experience_years': 7, 'bio': 'Former national powerlifting finalist specializing in barbell mechanics.', 'is_available_for_booking': true, 'is_active': true, 'assigned_members_count': 6, 'availabilities': [{'id': 1, 'trainer_id': 3, 'gym_id': 1, 'day_of_week': 0, 'start_time': '08:00', 'end_time': '12:00', 'is_active': true}, {'id': 2, 'trainer_id': 3, 'gym_id': 1, 'day_of_week': 2, 'start_time': '14:00', 'end_time': '19:00', 'is_active': true}]},
          {'id': 4, 'user_id': 6, 'gym_id': 1, 'gym_name': 'Iron Peak Fitness', 'gym_currency': 'USD', 'username': 'coach_maya', 'email': 'maya@ironpeak.fit', 'first_name': 'Maya', 'last_name': 'Lin', 'full_name': 'Maya Lin', 'specialty': 'HIIT & Conditioning', 'hourly_rate': '50.00', 'experience_years': 5, 'bio': 'Metabolic conditioning and endurance coach for hybrid athletes.', 'is_available_for_booking': true, 'is_active': true, 'assigned_members_count': 4, 'availabilities': [{'id': 4, 'trainer_id': 4, 'gym_id': 1, 'day_of_week': 1, 'start_time': '07:00', 'end_time': '11:00', 'is_active': true}]},
        ])),
        200,
      );
    }
    return http.Response('{}', 200);
  });
}

void main() {
  const outDir = r'C:\Users\David\.gemini\antigravity\brain\052ad64b-30e0-4689-a5eb-1a5f66fee575\scratch\screenshots';
  setUpAll(() async {
    Directory(outDir).createSync(recursive: true);
    await _loadRealFonts();
  });

  testWidgets('Capture Auth, Onboarding & Settings screens', (tester) async {
    tester.view.physicalSize = const Size(1030, 2288);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    var deps = _buildDeps(_richMockClient('guest'));
    await deps.session.initialize();
    var key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: GymGridApp(deps: deps)));
    await _snap(tester, key, outDir, '01_login_light.png');

    await deps.session.setThemeMode(ThemeMode.dark);
    await _snap(tester, key, outDir, '02_login_dark.png');
    await deps.session.setThemeMode(ThemeMode.light);

    await tester.tap(find.text('Forgot password?'));
    await _snap(tester, key, outDir, '03_forgot_password.png');
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Create Gym Admin Account'));
    await tester.tap(find.text('Create Gym Admin Account'));
    await _snap(tester, key, outDir, '04_admin_register.png');

    deps = _buildDeps(_richMockClient('gym_admin', adminNoGym: true));
    await deps.tokenStorage.saveTokens(accessToken: 'acc', refreshToken: 'ref');
    await deps.session.initialize();
    key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: GymGridApp(deps: deps)));
    await _snap(tester, key, outDir, '05_create_gym.png');
  });

  testWidgets('Capture all Admin Portal screens', (tester) async {
    tester.view.physicalSize = const Size(1030, 2288);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final deps = _buildDeps(_richMockClient('gym_admin'));
    await deps.tokenStorage.saveTokens(accessToken: 'acc', refreshToken: 'ref');
    await deps.session.initialize();
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: GymGridApp(deps: deps)));

    await _snap(tester, key, outDir, '07_admin_dashboard.png');
    await tester.tap(find.text('Check-In'));
    await _snap(tester, key, outDir, '08_admin_checkin.png');
    await tester.tap(find.text('Members'));
    await _snap(tester, key, outDir, '09_admin_members.png');
    await tester.tap(find.text('Alex Rivera').first);
    await _snap(tester, key, outDir, '10_admin_member_detail.png');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manage'));
    await _snap(tester, key, outDir, '11_admin_ops.png');

    for (final m in [
      ('Plans', '12_admin_plans.png'),
      ('Lockers', '13_admin_lockers.png'),
      ('Payments', '14_admin_payments.png'),
      ('Trainers', '15_admin_trainers.png'),
      ('Reports', '16_admin_reports.png'),
      ('Audit', '17_admin_audits.png'),
      ('Store', '27_admin_store.png'),
    ]) {
      await tester.ensureVisible(find.text(m.$1));
      await tester.tap(find.text(m.$1));
      await _snap(tester, key, outDir, m.$2);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byTooltip('Account settings'));
    await _snap(tester, key, outDir, '06_settings.png');
  });

  testWidgets('Capture all Member Portal screens', (tester) async {
    tester.view.physicalSize = const Size(1030, 2288);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final deps = _buildDeps(_richMockClient('member'));
    await deps.tokenStorage.saveTokens(accessToken: 'acc', refreshToken: 'ref');
    await deps.session.initialize();
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: GymGridApp(deps: deps)));

    await _snap(tester, key, outDir, '18_member_pass.png');
    await tester.ensureVisible(find.text('Browse Club Trainers & Book Session'));
    await tester.tap(find.text('Browse Club Trainers & Book Session'));
    await _snap(tester, key, outDir, '22_member_trainers.png');
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Workouts'));
    await _snap(tester, key, outDir, '19_member_workouts.png');
    await tester.tap(find.text('Plans'));
    await _snap(tester, key, outDir, '20_member_plans.png');
    await tester.tap(find.text('Shop'));
    await _snap(tester, key, outDir, '21_member_shop.png');
  });

  testWidgets('Capture all Trainer Portal screens', (tester) async {
    tester.view.physicalSize = const Size(1030, 2288);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final deps = _buildDeps(_richMockClient('trainer'));
    await deps.tokenStorage.saveTokens(accessToken: 'acc', refreshToken: 'ref');
    await deps.session.initialize();
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: GymGridApp(deps: deps)));

    await _snap(tester, key, outDir, '23_trainer_today.png');
    await tester.tap(find.text('Bookings'));
    await _snap(tester, key, outDir, '24_trainer_bookings.png');
    await tester.tap(find.text('Athletes'));
    await _snap(tester, key, outDir, '25_trainer_athletes.png');
    await tester.tap(find.text('Slots'));
    await _snap(tester, key, outDir, '26_trainer_slots.png');
  });
}
