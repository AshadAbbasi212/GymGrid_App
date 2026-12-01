import 'package:flutter_test/flutter_test.dart';
import 'package:gymgrid_mobile/app.dart';
import 'package:gymgrid_mobile/core/app_state.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

const String _backendUrl = 'http://10.0.2.2:8001/api/v1';

Future<void> _signInAs(
  WidgetTester tester, {
  required String username,
  required String password,
}) async {
  await tester.enterText(find.byType(TextFormField).first, username);
  await tester.enterText(find.byType(TextFormField).last, password);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Sign In'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Sign In'));
  // Wait for real network round-trips to FastAPI + Supabase Postgres.
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 500));
    if (find.text('Sign In').evaluate().isEmpty) break;
  }
  await tester.pumpAndSettle(const Duration(seconds: 2));
}

Future<void> _signOutThroughSettings(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Account settings'));
  await tester.pumpAndSettle(const Duration(seconds: 1));
  await tester.ensureVisible(find.text('Sign Out'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Sign Out'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Sign Out').last);
  await tester.pumpAndSettle(const Duration(seconds: 3));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Full On-Device Android Emulator E2E across Admin, Member & Trainer', (
    tester,
  ) async {
    final deps = AppDependencies.create();
    await deps.tokenStorage.clearTokens();
    await deps.session.initialize();
    await deps.session.setApiBaseUrl(_backendUrl);

    await tester.pumpWidget(GymGridApp(deps: deps));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(find.text('Welcome back'), findsOneWidget);

    // 1. Gym Admin Portal (seeded admin_ironpeak)
    await _signInAs(tester, username: 'admin_ironpeak', password: 'GymAdmin123!');

    expect(find.text('Iron Peak Fitness'), findsOneWidget);
    expect(find.text('Active Members'), findsOneWidget);

    await tester.tap(find.text('Check-In'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Scan QR'), findsOneWidget);

    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Alex Rivera'), findsOneWidget);

    await tester.tap(find.text('Store & Ops'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Whey Protein Isolate Shake'), findsOneWidget);

    await _signOutThroughSettings(tester);
    expect(find.text('Welcome back'), findsOneWidget);

    // 2. Member Portal (seeded alex_member)
    await _signInAs(tester, username: 'alex_member', password: 'Member123!');

    expect(find.text('Iron Peak Fitness'), findsOneWidget);
    expect(find.textContaining('GYMGRID:MEMBER:'), findsOneWidget);

    await tester.tap(find.text('Workouts'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Daily Workout Log'), findsOneWidget);

    await tester.tap(find.text('Plans'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Iron Peak Fitness Plans'), findsOneWidget);
    expect(find.textContaining('Changing gyms is disabled'), findsOneWidget);

    await tester.tap(find.text('Shop'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Whey Protein Isolate Shake'), findsOneWidget);

    await _signOutThroughSettings(tester);
    expect(find.text('Welcome back'), findsOneWidget);

    // 3. Trainer Portal (seeded coach_marcus)
    await _signInAs(tester, username: 'coach_marcus', password: 'Trainer123!');

    expect(find.text('Marcus Vance'), findsOneWidget);
    expect(find.text('Available for booking'), findsOneWidget);

    await tester.tap(find.text('Bookings'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Sara Chen').first, findsOneWidget);

    await tester.tap(find.text('Athletes'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Sara Chen').first, findsOneWidget);

    await tester.tap(find.text('Slots'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Weekly Availability'), findsOneWidget);

    await _signOutThroughSettings(tester);
    expect(find.text('Welcome back'), findsOneWidget);
  });
}
