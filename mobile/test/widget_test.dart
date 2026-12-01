import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymgrid_mobile/app.dart';
import 'package:gymgrid_mobile/core/app_state.dart';
import 'package:gymgrid_mobile/core/utils/formatters.dart';
import 'package:gymgrid_mobile/data/models/auth_models.dart';
import 'package:gymgrid_mobile/data/models/gym_models.dart';
import 'package:gymgrid_mobile/data/models/member_models.dart';
import 'package:gymgrid_mobile/data/repositories/admin_repository.dart';
import 'package:gymgrid_mobile/data/repositories/auth_repository.dart';
import 'package:gymgrid_mobile/data/repositories/member_repository.dart';
import 'package:gymgrid_mobile/data/repositories/trainer_repository.dart';
import 'package:gymgrid_mobile/data/services/api_client.dart';
import 'package:gymgrid_mobile/data/services/token_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class InMemoryKeyValueStore implements KeyValueStore {
  final Map<String, String> _secure = {};
  final Map<String, String> _prefs = {};

  @override
  Future<void> deletePref(String key) async => _prefs.remove(key);

  @override
  Future<void> deleteSecure(String key) async => _secure.remove(key);

  @override
  Future<String?> readPref(String key) async => _prefs[key];

  @override
  Future<String?> readSecure(String key) async => _secure[key];

  @override
  Future<void> writePref(String key, String value) async => _prefs[key] = value;

  @override
  Future<void> writeSecure(String key, String value) async => _secure[key] = value;
}

AppDependencies _buildTestDeps(MockClient mockClient) {
  final storage = TokenStorage(store: InMemoryKeyValueStore());
  late final SessionController session;
  final apiClient = ApiClient(
    tokenStorage: storage,
    httpClient: mockClient,
    initialBaseUrl: 'http://localhost:8000/api/v1',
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

void main() {
  group('Model serialization & helpers', () {
    test('parseDecimal handles string and numeric Decimal payloads', () {
      expect(parseDecimal('49.99'), closeTo(49.99, 0.001));
      expect(parseDecimal(135), closeTo(135.0, 0.001));
      expect(parseDecimal(null, 5.0), closeTo(5.0, 0.001));
      expect(formatMoney(49.99, 'USD'), r'$49.99');
      expect(formatMoney(4500, 'PKR'), contains('PKR'));
    });

    test('MembershipPlanModel & MemberModel parse FastAPI JSON', () {
      final plan = MembershipPlanModel.fromJson({
        'id': 2,
        'gym_id': 1,
        'gym_name': 'Iron Peak Fitness',
        'gym_currency': 'PKR',
        'name': 'Quarterly Pro',
        'price': '15000.00',
        'duration_in_days': 90,
        'is_active': true,
      });
      expect(plan.price, 15000.0);
      expect(plan.gymCurrency, 'PKR');

      final member = MemberModel.fromJson({
        'id': 12,
        'user_id': 44,
        'gym_id': 1,
        'gym_name': 'Iron Peak Fitness',
        'gym_currency': 'USD',
        'username': 'alex_member',
        'email': 'alex@example.com',
        'first_name': 'Alex',
        'last_name': 'Rivera',
        'full_name': 'Alex Rivera',
        'phone': '555-0101',
        'address': '10 Oak St',
        'is_active': true,
        'is_expired': false,
        'is_overdue': false,
        'days_remaining': 20,
        'created_at': '2026-11-01T00:00:00Z',
        'updated_at': '2026-11-01T00:00:00Z',
      });
      expect(member.qrPayload, 'GYMGRID:MEMBER:12:1');
      expect(UserRole.fromApi('gym_admin'), UserRole.gymAdmin);
    });
  });

  group('Routing & Portal UI', () {
    testWidgets('Unauthenticated user renders LoginScreen with Gym Admin signup CTA', (
      WidgetTester tester,
    ) async {
      final mockClient = MockClient((req) async => http.Response('{}', 404));
      final deps = _buildTestDeps(mockClient);
      await deps.session.initialize();

      await tester.pumpWidget(GymGridApp(deps: deps));
      await tester.pumpAndSettle();

      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('Create Gym Admin Account'), findsOneWidget);
    });

    testWidgets('Gym Admin without a gym is routed to CreateGymScreen', (
      WidgetTester tester,
    ) async {
      final mockClient = MockClient((req) async {
        if (req.url.path.endsWith('/auth/login')) {
          return http.Response(
            jsonEncode({
              'access_token': 'acc',
              'refresh_token': 'ref',
              'token_type': 'bearer',
              'expires_in': 1800,
              'user': {
                'id': 1,
                'username': 'newadmin',
                'email': 'newadmin@example.com',
                'first_name': 'New',
                'last_name': 'Admin',
                'full_name': 'New Admin',
                'role': 'gym_admin',
                'phone': '',
                'address': '',
                'is_active': true,
                'gym_id': null,
              },
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      });

      final deps = _buildTestDeps(mockClient);
      await deps.session.initialize();
      await tester.pumpWidget(GymGridApp(deps: deps));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'newadmin');
      await tester.enterText(find.byType(TextFormField).last, 'Password123!');
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(find.text('Set Up Your Gym'), findsOneWidget);
      expect(find.text('Launch My Gym'), findsOneWidget);
    });

    testWidgets('Member portal shows QR pass and locked club plans tab without gym switching', (
      WidgetTester tester,
    ) async {
      final mockClient = MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/auth/me')) {
          return http.Response(
            jsonEncode({
              'id': 7,
              'username': 'alex_member',
              'email': 'alex@example.com',
              'first_name': 'Alex',
              'last_name': 'Rivera',
              'full_name': 'Alex Rivera',
              'role': 'member',
              'phone': '555-1111',
              'address': '10 Oak St',
              'is_active': true,
              'gym_id': 1,
              'member_id': 12,
            }),
            200,
          );
        }
        if (p.endsWith('/member/me/notifications')) {
          return http.Response(jsonEncode({'unread_count': 0, 'items': []}), 200);
        }
        if (p.endsWith('/member/me')) {
          return http.Response(
            jsonEncode({
              'user': {
                'id': 7,
                'username': 'alex_member',
                'email': 'alex@example.com',
                'first_name': 'Alex',
                'last_name': 'Rivera',
                'full_name': 'Alex Rivera',
                'role': 'member',
                'phone': '555-1111',
                'address': '10 Oak St',
                'is_active': true,
                'gym_id': 1,
                'member_id': 12,
              },
              'member': {
                'id': 12,
                'user_id': 7,
                'gym_id': 1,
                'gym_name': 'Iron Peak Fitness',
                'gym_currency': 'USD',
                'username': 'alex_member',
                'email': 'alex@example.com',
                'first_name': 'Alex',
                'last_name': 'Rivera',
                'full_name': 'Alex Rivera',
                'phone': '555-1111',
                'address': '10 Oak St',
                'membership_plan_id': 1,
                'membership_plan_name': 'Monthly Pass',
                'membership_plan_price': '49.99',
                'membership_plan_duration_days': 30,
                'start_date': '2026-11-01',
                'end_date': '2026-12-01',
                'is_active': true,
                'is_expired': false,
                'is_overdue': false,
                'days_remaining': 12,
              },
            }),
            200,
          );
        }
        if (p.endsWith('/member/me/attendance') || p.endsWith('/member/me/payments')) {
          return http.Response(
            jsonEncode({'items': [], 'total': 0, 'page': 1, 'page_size': 20, 'total_pages': 1}),
            200,
          );
        }
        if (p.endsWith('/plans')) {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 1,
                  'gym_id': 1,
                  'gym_name': 'Iron Peak Fitness',
                  'gym_currency': 'USD',
                  'name': 'Monthly Pass',
                  'price': '49.99',
                  'duration_in_days': 30,
                  'is_active': true,
                }
              ],
              'total': 1,
              'page': 1,
              'page_size': 100,
              'total_pages': 1,
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      });

      final deps = _buildTestDeps(mockClient);
      await deps.tokenStorage.saveTokens(accessToken: 'acc', refreshToken: 'ref');
      await deps.session.initialize();

      await tester.pumpWidget(GymGridApp(deps: deps));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Show code'));
      await tester.tap(find.text('Show code'));
      await tester.pumpAndSettle();
      expect(find.text('GYMGRID:MEMBER:12:1'), findsOneWidget);
      expect(find.text('Iron Peak Fitness'), findsOneWidget);

      await tester.tap(find.text('Plans'));
      await tester.pumpAndSettle();

      expect(find.text('Iron Peak Fitness Plans'), findsOneWidget);
      expect(find.textContaining('Changing gyms is disabled'), findsOneWidget);
    });

    testWidgets('Gym Admin dashboard loads stats and opens Members roster tab', (
      WidgetTester tester,
    ) async {
      final mockClient = MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/auth/me')) {
          return http.Response(
            jsonEncode({
              'id': 2,
              'username': 'iron_admin',
              'email': 'admin@ironpeak.test',
              'first_name': 'Sam',
              'last_name': 'Vance',
              'full_name': 'Sam Vance',
              'role': 'gym_admin',
              'phone': '555-0100',
              'address': '100 Main St',
              'is_active': true,
              'gym_id': 1,
            }),
            200,
          );
        }
        if (p.endsWith('/gyms')) {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 1,
                  'name': 'Iron Peak Fitness',
                  'address': '420 Summit Ave',
                  'contact_number': '+1-555-0142',
                  'currency': 'USD',
                  'is_active': true,
                }
              ],
              'total': 1,
              'page': 1,
              'page_size': 20,
              'total_pages': 1,
            }),
            200,
          );
        }
        if (p.endsWith('/dashboard/stats')) {
          return http.Response(
            jsonEncode({
              'total_members': 18,
              'active_members': 15,
              'inactive_members': 3,
              'pending_activation_count': 1,
              'expiring_soon': 2,
              'expired_members': 1,
              'currency': 'USD',
              'revenue_this_month': '1250.00',
              'pending_payments_count': 1,
              'pending_payments_amount': '49.99',
              'unpaid_or_overdue_count': 1,
              'total_lockers': 20,
              'available_lockers': 12,
              'occupied_lockers': 8,
              'total_plans': 3,
            }),
            200,
          );
        }
        if (p.endsWith('/reminders/notifications')) {
          return http.Response(jsonEncode({'unread_count': 0, 'items': []}), 200);
        }
        if (p.endsWith('/members')) {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 12,
                  'user_id': 7,
                  'gym_id': 1,
                  'gym_name': 'Iron Peak Fitness',
                  'gym_currency': 'USD',
                  'username': 'alex_member',
                  'email': 'alex@example.com',
                  'first_name': 'Alex',
                  'last_name': 'Rivera',
                  'full_name': 'Alex Rivera',
                  'phone': '555-1111',
                  'address': '10 Oak St',
                  'membership_plan_id': 1,
                  'membership_plan_name': 'Monthly Pass',
                  'is_active': true,
                  'is_expired': false,
                  'is_overdue': false,
                  'days_remaining': 12,
                }
              ],
              'total': 1,
              'page': 1,
              'page_size': 30,
              'total_pages': 1,
            }),
            200,
          );
        }
        if (p.endsWith('/plans') || p.endsWith('/lockers') || p.endsWith('/trainers')) {
          return http.Response(
            jsonEncode({'items': [], 'total': 0, 'page': 1, 'page_size': 20, 'total_pages': 1}),
            200,
          );
        }
        return http.Response('{}', 200);
      });

      final deps = _buildTestDeps(mockClient);
      await deps.tokenStorage.saveTokens(accessToken: 'acc', refreshToken: 'ref');
      await deps.session.initialize();

      await tester.pumpWidget(GymGridApp(deps: deps));
      await tester.pumpAndSettle();

      expect(find.text('Active Members'), findsOneWidget);
      expect(find.text('Locker Occupancy'), findsOneWidget);

      await tester.tap(find.text('Members'));
      await tester.pumpAndSettle();

      expect(find.text('Alex Rivera'), findsOneWidget);
      expect(find.text('Add'), findsOneWidget);
    });

    testWidgets('Trainer portal renders labeled booking toggle and KPIs', (
      WidgetTester tester,
    ) async {
      final mockClient = MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/auth/me')) {
          return http.Response(
            jsonEncode({
              'id': 5,
              'username': 'coach_maya',
              'email': 'maya@ironpeak.test',
              'first_name': 'Maya',
              'last_name': 'Lin',
              'full_name': 'Maya Lin',
              'role': 'trainer',
              'phone': '555-0202',
              'address': 'Iron Peak',
              'is_active': true,
              'gym_id': 1,
            }),
            200,
          );
        }
        if (p.endsWith('/trainers/me/notifications')) {
          return http.Response(jsonEncode({'unread_count': 0, 'items': []}), 200);
        }
        if (p.endsWith('/trainers/me')) {
          return http.Response(
            jsonEncode({
              'trainer': {
                'id': 3,
                'user_id': 5,
                'gym_id': 1,
                'gym_name': 'Iron Peak Fitness',
                'gym_currency': 'USD',
                'username': 'coach_maya',
                'email': 'maya@ironpeak.test',
                'first_name': 'Maya',
                'last_name': 'Lin',
                'full_name': 'Maya Lin',
                'phone': '555-0202',
                'specialty': 'Strength & Hypertrophy',
                'hourly_rate': '65.00',
                'experience_years': 6,
                'is_available_for_booking': true,
                'is_active': true,
                'assigned_members_count': 4,
                'availabilities': [],
              },
              'assigned_members_count': 4,
              'pending_bookings_count': 1,
              'confirmed_bookings_count': 2,
            }),
            200,
          );
        }
        if (p.endsWith('/trainers/bookings')) {
          return http.Response(
            jsonEncode({'items': [], 'total': 0, 'page': 1, 'page_size': 50, 'total_pages': 1}),
            200,
          );
        }
        return http.Response('{}', 200);
      });

      final deps = _buildTestDeps(mockClient);
      await deps.tokenStorage.saveTokens(accessToken: 'acc', refreshToken: 'ref');
      await deps.session.initialize();

      await tester.pumpWidget(GymGridApp(deps: deps));
      await tester.pumpAndSettle();

      expect(find.text('Maya Lin'), findsOneWidget);
      expect(find.text('Available for booking'), findsOneWidget);
      expect(find.text('Assigned Athletes'), findsOneWidget);
    });
  });

  group('Accessibility Guidelines', () {
    testWidgets('LoginScreen meets tap target, labeling, and contrast guidelines (light & dark)', (
      WidgetTester tester,
    ) async {
      final a11yHandle = tester.ensureSemantics();
      final mockClient = MockClient((req) async => http.Response('{}', 404));
      final deps = _buildTestDeps(mockClient);
      await deps.session.initialize();

      await tester.pumpWidget(GymGridApp(deps: deps));
      await tester.pumpAndSettle();

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await deps.session.setThemeMode(ThemeMode.dark);
      await tester.pumpAndSettle();

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      a11yHandle.dispose();
    });

    testWidgets('Admin Dashboard & Members hold at 320dp width with 200% text scaling (light & dark)', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 740));
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

      final mockClient = MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/auth/me')) {
          return http.Response(
            jsonEncode({
              'id': 2,
              'username': 'iron_admin',
              'email': 'admin@ironpeak.test',
              'first_name': 'Sam',
              'last_name': 'Vance',
              'full_name': 'Sam Vance',
              'role': 'gym_admin',
              'phone': '555-0100',
              'address': '100 Main St',
              'is_active': true,
              'gym_id': 1,
            }),
            200,
          );
        }
        if (p.endsWith('/gyms')) {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 1,
                  'name': 'Iron Peak Fitness',
                  'address': '420 Summit Ave',
                  'contact_number': '+1-555-0142',
                  'currency': 'USD',
                  'is_active': true,
                }
              ],
              'total': 1,
              'page': 1,
              'page_size': 20,
              'total_pages': 1,
            }),
            200,
          );
        }
        if (p.endsWith('/dashboard/stats')) {
          return http.Response(
            jsonEncode({
              'total_members': 18,
              'active_members': 15,
              'inactive_members': 3,
              'pending_activation_count': 1,
              'expiring_soon': 2,
              'expired_members': 1,
              'currency': 'USD',
              'revenue_this_month': '1250.00',
              'pending_payments_count': 1,
              'pending_payments_amount': '49.99',
              'unpaid_or_overdue_count': 1,
              'total_lockers': 20,
              'available_lockers': 12,
              'occupied_lockers': 8,
              'total_plans': 3,
            }),
            200,
          );
        }
        if (p.endsWith('/reminders/notifications')) {
          return http.Response(jsonEncode({'unread_count': 0, 'items': []}), 200);
        }
        if (p.endsWith('/members')) {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 12,
                  'user_id': 7,
                  'gym_id': 1,
                  'gym_name': 'Iron Peak Fitness',
                  'gym_currency': 'USD',
                  'username': 'alex_member',
                  'email': 'alex@example.com',
                  'first_name': 'Alex',
                  'last_name': 'Rivera',
                  'full_name': 'Alex Rivera',
                  'phone': '555-1111',
                  'address': '10 Oak St',
                  'membership_plan_id': 1,
                  'membership_plan_name': 'Monthly Pass',
                  'is_active': true,
                  'is_expired': false,
                  'is_overdue': false,
                  'days_remaining': 12,
                }
              ],
              'total': 1,
              'page': 1,
              'page_size': 30,
              'total_pages': 1,
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      });

      final deps = _buildTestDeps(mockClient);
      await deps.tokenStorage.saveTokens(accessToken: 'acc', refreshToken: 'ref');
      await deps.session.initialize();

      await tester.pumpWidget(GymGridApp(deps: deps));
      await tester.pumpAndSettle();
      expect(find.text('Active Members'), findsOneWidget);

      await deps.session.setThemeMode(ThemeMode.dark);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Members'));
      await tester.pumpAndSettle();
      expect(find.text('Alex Rivera'), findsOneWidget);
    });
  });
}
