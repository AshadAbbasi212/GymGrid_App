import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_state.dart';
import '../../../core/widgets/volt_navigation.dart';
import '../../../data/models/auth_models.dart';
import '../../features/admin/admin_checkin_tab.dart';
import '../../features/admin/admin_dashboard_tab.dart';
import '../../features/admin/admin_management_screens.dart';
import '../../features/admin/admin_member_detail_screen.dart';
import '../../features/admin/admin_members_tab.dart';
import '../../features/admin/admin_ops_tab.dart';
import '../../features/admin/admin_shell.dart';
import '../../features/admin/admin_store_screen.dart';
// import '../../features/auth/forgot_password_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/auth/settings_screen.dart';
import '../../features/gym_setup/create_gym_screen.dart';
import '../../features/member/member_pass_tab.dart';
import '../../features/member/member_plans_tab.dart';
import '../../features/member/member_shell.dart';
import '../../features/member/member_shop_tab.dart';
import '../../features/member/member_trainers_screen.dart';
import '../../features/member/member_workouts_tab.dart';
import '../../features/trainer/trainer_athletes_tab.dart';
import '../../features/trainer/trainer_bookings_tab.dart';
import '../../features/trainer/trainer_shell.dart';
import '../../features/trainer/trainer_slots_tab.dart';
import '../../features/trainer/trainer_today_tab.dart';

GoRouter createAppRouter(SessionController session) {
  String homeForUser(UserModel user) {
    return switch (user.role) {
      UserRole.gymAdmin => user.gymId == null ? '/create-gym' : '/admin',
      UserRole.member => '/member',
      UserRole.trainer => '/trainer',
    };
  }

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: session,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      if (session.isInitializing) {
        return loc == '/splash' ? null : '/splash';
      }

      final user = session.user;
      const publicPaths = {'/login', '/register'}; // '/forgot-password' temporarily disabled

      if (user == null) {
        return publicPaths.contains(loc) ? null : '/login';
      }

      final targetHome = homeForUser(user);
      if (loc == '/splash' || publicPaths.contains(loc)) {
        return targetHome;
      }

      if (loc == '/create-gym') {
        if (user.role != UserRole.gymAdmin || user.gymId != null) {
          return targetHome;
        }
        return null;
      }

      if (loc.startsWith('/admin') &&
          (user.role != UserRole.gymAdmin || user.gymId == null)) {
        return targetHome;
      }

      if (loc.startsWith('/member') && user.role != UserRole.member) {
        return targetHome;
      }

      if (loc.startsWith('/trainer') && user.role != UserRole.trainer) {
        return targetHome;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, _) => const _SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (_, _) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (_, _) => const AdminRegisterScreen(),
      ),
      // GoRoute(
      //   path: '/forgot-password',
      //   builder: (_, _) => const ForgotPasswordScreen(),
      // ),
      GoRoute(
        path: '/create-gym',
        builder: (_, _) => const CreateGymScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (_, _) => const SettingsScreen(),
      ),

      // --- Gym Admin Shell & Sub-Routes ---
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AdminShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/admin', builder: (_, _) => const AdminDashboardTab()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/admin/checkin', builder: (_, _) => const AdminCheckInTab()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/admin/members', builder: (_, _) => const AdminMembersTab()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/admin/ops', builder: (_, _) => const AdminOpsTab()),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/admin/member/:id',
        builder: (_, state) => AdminMemberDetailScreen(
          memberId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
        ),
      ),
      GoRoute(path: '/admin/plans', builder: (_, _) => const AdminPlansScreen()),
      GoRoute(path: '/admin/lockers', builder: (_, _) => const AdminLockersScreen()),
      GoRoute(path: '/admin/payments', builder: (_, _) => const AdminPaymentsScreen()),
      GoRoute(path: '/admin/trainers', builder: (_, _) => const AdminTrainersScreen()),
      GoRoute(path: '/admin/reports', builder: (_, _) => const AdminReportsScreen()),
      GoRoute(path: '/admin/audits', builder: (_, _) => const AdminAuditsScreen()),
      GoRoute(path: '/admin/store', builder: (_, _) => const AdminStoreScreen()),

      // --- Member Shell & Sub-Routes ---
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => MemberShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/member', builder: (_, _) => const MemberPassTab()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/member/workouts', builder: (_, _) => const MemberWorkoutsTab()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/member/plans', builder: (_, _) => const MemberPlansTab()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/member/shop', builder: (_, _) => const MemberShopTab()),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/member/trainers',
        builder: (_, _) => const MemberTrainersScreen(),
      ),

      // --- Trainer Shell ---
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => TrainerShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/trainer', builder: (_, _) => const TrainerTodayTab()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/trainer/bookings', builder: (_, _) => const TrainerBookingsTab()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/trainer/athletes', builder: (_, _) => const TrainerAthletesTab()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/trainer/slots', builder: (_, _) => const TrainerSlotsTab()),
            ],
          ),
        ],
      ),
    ],
  );
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GymGridLogo(size: 76, radius: 20),
            SizedBox(height: 18),
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text('Loading GymGrid...'),
          ],
        ),
      ),
    );
  }
}
