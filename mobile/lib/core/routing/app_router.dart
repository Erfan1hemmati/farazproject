import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/login_screen.dart';
import '../../features/auth/otp_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/city/city_screen.dart';
import '../../features/city/report_flow_screen.dart';
import '../../features/city/report_success_screen.dart';
import '../../features/education/article_detail_screen.dart';
import '../../features/education/course_detail_screen.dart';
import '../../features/education/education_screen.dart';
import '../../features/education/video_detail_screen.dart';
import '../../features/employment/employment_screen.dart';
import '../../features/employment/job_detail_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/ideas/idea_detail_screen.dart';
import '../../features/ideas/ideas_screen.dart';
import '../../features/ideas/submit_idea_screen.dart';
import '../../features/news/news_detail_screen.dart';
import '../../features/news/news_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/profile/edit_profile_screen.dart';
import '../../features/profile/profile_lists_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/profile/settings_screen.dart';
import '../../features/search/global_search_screen.dart';
import '../../features/transport/live_bus_map_screen.dart';
import '../../features/splash/splash_screen.dart';
import '../../shared/providers/app_providers.dart';
import 'app_shell.dart';

final _rootKey = GlobalKey<NavigatorState>();

class _RouterRefresh extends ChangeNotifier {
  void notify() => notifyListeners();
}

CustomTransitionPage<void> _page(Widget child, GoRouterState state) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    transitionsBuilder: (context, animation, secondary, child) {
      final curved =
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position:
              Tween<Offset>(begin: const Offset(-0.06, 0), end: Offset.zero)
                  .animate(curved),
          child: child,
        ),
      );
    },
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh();
  ref.onDispose(refresh.dispose);
  ref.listen(authControllerProvider, (_, __) => refresh.notify());
  ref.listen(onboardingControllerProvider, (_, __) => refresh.notify());

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    debugLogDiagnostics: false,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final onboardingDone = ref.read(onboardingControllerProvider);
      final path = state.matchedLocation;
      final isSplash = path == '/splash';
      final isAuth = path == '/login' || path == '/otp' || path == '/register';
      final isOnboarding = path == '/onboarding';

      if (auth.status == AuthStatus.loading) {
        return isSplash ? null : '/splash';
      }
      if (!onboardingDone) {
        return isOnboarding ? null : '/onboarding';
      }
      if (isOnboarding) {
        return auth.isAuthenticated ? '/home' : '/login';
      }
      if (auth.isAuthenticated && (isSplash || isAuth)) {
        return '/home';
      }
      if (!auth.isAuthenticated && !isAuth) {
        return '/login';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(
          path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
      GoRoute(
          path: '/login',
          pageBuilder: (_, state) => _page(const LoginScreen(), state)),
      GoRoute(
          path: '/register',
          pageBuilder: (_, state) => _page(const RegisterScreen(), state)),
      GoRoute(
        path: '/otp',
        pageBuilder: (_, state) {
          final data = state.extra is Map
              ? Map<String, dynamic>.from(state.extra as Map)
              : <String, dynamic>{};
          data['mobile'] ??= state.uri.queryParameters['mobile'];
          return _page(OtpScreen(data: data), state);
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                  path: '/transport',
                  builder: (_, __) => const LiveBusMapScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                  path: '/profile', builder: (_, __) => const ProfileScreen()),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/news',
        pageBuilder: (_, state) => _page(const NewsScreen(), state),
      ),
      GoRoute(
        path: '/news/:id',
        pageBuilder: (_, state) =>
            _page(NewsDetailScreen(id: state.pathParameters['id']!), state),
      ),
      GoRoute(
        path: '/profile/settings',
        pageBuilder: (_, state) => _page(const SettingsScreen(), state),
      ),
      GoRoute(
        path: '/profile/edit',
        pageBuilder: (_, state) => _page(const EditProfileScreen(), state),
      ),
      GoRoute(
        path: '/profile/saved',
        pageBuilder: (_, state) => _page(
            const ProfileListScreen(type: ProfileListType.savedJobs), state),
      ),
      GoRoute(
        path: '/profile/ideas',
        pageBuilder: (_, state) =>
            _page(const ProfileListScreen(type: ProfileListType.ideas), state),
      ),
      GoRoute(
        path: '/profile/reports',
        pageBuilder: (_, state) => _page(
            const ProfileListScreen(type: ProfileListType.reports), state),
      ),
      GoRoute(
        path: '/profile/courses',
        pageBuilder: (_, state) => _page(
            const ProfileListScreen(type: ProfileListType.courses), state),
      ),
      GoRoute(
        path: '/employment',
        pageBuilder: (_, state) => _page(const EmploymentScreen(), state),
        routes: [
          GoRoute(
            path: ':id',
            pageBuilder: (_, state) =>
                _page(JobDetailScreen(id: state.pathParameters['id']!), state),
          ),
        ],
      ),
      GoRoute(
        path: '/education',
        pageBuilder: (_, state) => _page(const EducationScreen(), state),
        routes: [
          GoRoute(
            path: 'course/:id',
            pageBuilder: (_, state) => _page(
                CourseDetailScreen(id: state.pathParameters['id']!), state),
          ),
          GoRoute(
            path: 'article/:id',
            pageBuilder: (_, state) => _page(
                ArticleDetailScreen(id: state.pathParameters['id']!), state),
          ),
          GoRoute(
            path: 'video/:id',
            pageBuilder: (_, state) {
              final data = state.extra is Map
                  ? Map<String, dynamic>.from(state.extra as Map)
                  : <String, dynamic>{};
              return _page(
                  VideoDetailScreen(
                      id: state.pathParameters['id']!, data: data),
                  state);
            },
          ),
        ],
      ),
      GoRoute(
        path: '/ideas',
        pageBuilder: (_, state) => _page(const IdeasScreen(), state),
        routes: [
          GoRoute(
            path: 'new',
            pageBuilder: (_, state) => _page(const SubmitIdeaScreen(), state),
          ),
          GoRoute(
            path: ':id',
            pageBuilder: (_, state) =>
                _page(IdeaDetailScreen(id: state.pathParameters['id']!), state),
          ),
        ],
      ),
      GoRoute(
        path: '/city',
        pageBuilder: (_, state) => _page(const CityScreen(), state),
      ),
      GoRoute(
        path: '/city/report/new',
        pageBuilder: (_, state) => _page(const ReportFlowScreen(), state),
      ),
      GoRoute(
        path: '/city/report/success',
        pageBuilder: (_, state) {
          final data = state.extra is Map
              ? Map<String, dynamic>.from(state.extra as Map)
              : <String, dynamic>{};
          return _page(ReportSuccessScreen(data: data), state);
        },
      ),
      GoRoute(
        path: '/notifications',
        pageBuilder: (_, state) => _page(const NotificationsScreen(), state),
      ),
      GoRoute(
        path: '/search',
        pageBuilder: (_, state) => _page(const GlobalSearchScreen(), state),
      ),
    ],
  );
});
