import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymgrid_mobile/app.dart';
import 'package:gymgrid_mobile/core/app_state.dart';
import 'package:gymgrid_mobile/data/repositories/admin_repository.dart';
import 'package:gymgrid_mobile/data/repositories/auth_repository.dart';
import 'package:gymgrid_mobile/data/repositories/member_repository.dart';
import 'package:gymgrid_mobile/data/repositories/trainer_repository.dart';
import 'package:gymgrid_mobile/data/services/api_client.dart';
import 'package:gymgrid_mobile/data/services/token_storage.dart';
import 'package:http/io_client.dart';
import 'package:material_ui/material_ui.dart';

class _DirectHttpOverrides extends HttpOverrides {}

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

AppDependencies _buildLiveDeps(HttpClient rawHttp) {
  final storage = TokenStorage(store: _MemStore());
  late final SessionController session;
  final api = ApiClient(
    tokenStorage: storage,
    httpClient: IOClient(rawHttp),
    initialBaseUrl: 'http://127.0.0.1:8001/api/v1',
    onSessionExpired: () => session.handleSessionExpired(),
  );
  final authRepo = AuthRepository(apiClient: api, tokenStorage: storage);
  session = SessionController(
    authRepository: authRepo,
    tokenStorage: storage,
    apiClient: api,
  );
  return AppDependencies(
    tokenStorage: storage,
    apiClient: api,
    authRepository: authRepo,
    adminRepository: AdminRepository(apiClient: api),
    memberRepository: MemberRepository(apiClient: api),
    trainerRepository: TrainerRepository(apiClient: api),
    session: session,
  );
}

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  String? stepName,
  Duration timeout = const Duration(seconds: 25),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) {
      await tester.pumpAndSettle();
      return;
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  }
  await tester.pumpAndSettle();
  if (finder.evaluate().isEmpty) {
    final visibleTexts = find
        .byType(Text)
        .evaluate()
        .map((e) => (e.widget as Text).data ?? '')
        .where((t) => t.isNotEmpty)
        .toList();
    final hasSpinner = find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
    fail(
      'Timed out waiting for ${stepName ?? finder}. hasSpinner=$hasSpinner visibleTexts=$visibleTexts',
    );
  }
  expect(finder, findsAtLeastNWidgets(1), reason: 'Timed out waiting for: ${stepName ?? finder}');
}

Future<void> _loginViaUi(
  WidgetTester tester, {
  required String username,
  required String password,
  required Finder expectedHomeFinder,
}) async {
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).first, username);
  await tester.enterText(find.byType(TextFormField).last, password);
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Sign In'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Sign In'));
  await tester.pump();
  await _pumpUntilFound(
    tester,
    expectedHomeFinder,
    stepName: 'login home for $username',
  );
}

Future<void> _logoutViaUi(WidgetTester tester) async {
  await tester.ensureVisible(find.byTooltip('Account settings'));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Account settings'));
  await _pumpUntilFound(tester, find.text('Password & Security'), stepName: 'SettingsScreen');
  await tester.ensureVisible(find.text('Sign Out'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Sign Out'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Sign Out').last);
  await _pumpUntilFound(tester, find.text('Welcome back'), stepName: 'LoginScreen after logout');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = _DirectHttpOverrides();

  testWidgets('Full UI WidgetTree drives LIVE FastAPI + Supabase across Admin, Member & Trainer', (
    tester,
  ) async {
    final rawHttp = HttpClient()..idleTimeout = Duration.zero;
    final deps = _buildLiveDeps(rawHttp);
    await tester.runAsync(() => deps.session.initialize());

    try {
      await tester.pumpWidget(GymGridApp(deps: deps));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);

    // 1. Live Admin UI -> Dashboard, Check-In, Members (+ Detail), Store & Ops (+ Plans, Lockers, Payments, Trainers, Reports, Audits)
    await _loginViaUi(
      tester,
      username: 'admin_ironpeak',
      password: 'GymAdmin123!',
      expectedHomeFinder: find.text('Iron Peak Fitness'),
    );
    await _pumpUntilFound(tester, find.text('Active Members'));
    expect(find.text('Locker Occupancy'), findsOneWidget);

    await tester.tap(find.text('Check-In'));
    await _pumpUntilFound(tester, find.text('Scan QR'));
    expect(find.text('Visits Today'), findsOneWidget);

    await tester.tap(find.text('Members'));
    await _pumpUntilFound(tester, find.text('Alex Rivera'));
    await tester.ensureVisible(find.text('Alex Rivera').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alex Rivera').first);
    await _pumpUntilFound(tester, find.text('Assign / Renew Plan'));
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Manage'));
    await _pumpUntilFound(tester, find.text('Plans'));

    for (final module in [
      ('Plans', 'Monthly Pass'),
      ('Lockers', 'Locker IP-01'),
      ('Payments', 'Payments & Overdue'),
      ('Trainers', 'Marcus Vance'),
      ('Reports', 'Total Revenue'),
      ('Audit', 'Audit Logs & Alerts'),
      ('Store', 'Whey Protein Isolate Shake'),
    ]) {
      await tester.ensureVisible(find.text(module.$1));
      await tester.pumpAndSettle();
      await tester.tap(find.text(module.$1));
      await _pumpUntilFound(tester, find.text(module.$2));
      expect(find.text(module.$2), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    await _logoutViaUi(tester);

    // 2. Live Member UI -> Pass, Trainers, Workouts, Locked Plans, Shop
    await _loginViaUi(
      tester,
      username: 'alex_member',
      password: 'Member123!',
      expectedHomeFinder: find.text('Iron Peak Fitness'),
    );
    await _pumpUntilFound(tester, find.text('READY FOR TURNSTILE SCAN'));
    await tester.ensureVisible(find.text('Show code'));
    await tester.tap(find.text('Show code'));
    await tester.pumpAndSettle();
    expect(find.textContaining('GYMGRID:MEMBER:'), findsOneWidget);
    expect(find.text('IP-01'), findsOneWidget);

    await tester.ensureVisible(find.text('Browse Club Trainers & Book Session'));
    await tester.tap(find.text('Browse Club Trainers & Book Session'));
    await _pumpUntilFound(tester, find.text('Available Coaches'));
    expect(find.text('Marcus Vance'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Workouts'));
    await _pumpUntilFound(tester, find.text('1-Tap Log Workout'));
    expect(find.text('1-Tap Log Workout'), findsOneWidget);

    await tester.tap(find.text('Plans'));
    await _pumpUntilFound(tester, find.text('Iron Peak Fitness Plans'));
    expect(find.textContaining('Changing gyms is disabled'), findsOneWidget);

    await tester.tap(find.text('Shop'));
    await _pumpUntilFound(tester, find.text('Whey Protein Isolate Shake'));

    await _logoutViaUi(tester);

    // 3. Live Trainer UI -> Today, Bookings, Athletes (+ Progress Sheet), Slots
    await _loginViaUi(
      tester,
      username: 'coach_marcus',
      password: 'Trainer123!',
      expectedHomeFinder: find.text('Marcus Vance'),
    );
    await _pumpUntilFound(tester, find.text('Available for booking'));

    await tester.tap(find.text('Bookings'));
    await _pumpUntilFound(tester, find.text('Sara Chen'));
    expect(find.text('Sara Chen').first, findsOneWidget);

    await tester.tap(find.text('Athletes'));
    await _pumpUntilFound(tester, find.text('Sara Chen'));
    await tester.tap(find.text('Sara Chen').first);
    await _pumpUntilFound(tester, find.text('Recent Workouts'));
    Navigator.of(tester.element(find.text('Recent Workouts'))).pop();
    await tester.pumpAndSettle();

      await tester.tap(find.text('Slots'));
      await _pumpUntilFound(tester, find.text('Weekly Availability'));

      await _logoutViaUi(tester);
    } finally {
      rawHttp.close(force: true);
      await tester.pump(const Duration(seconds: 16));
    }
  }, timeout: const Timeout(Duration(minutes: 4)));
}
