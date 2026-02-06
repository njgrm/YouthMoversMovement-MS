import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/constants/app_constants.dart';
import '../models/app_user.dart';
import '../repositories/auth_repository.dart';
import '../screens/auth/awaiting_approval_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/events/attendance_taking_screen.dart';
import '../screens/events/event_report_screen.dart';
import '../screens/events/events_list_screen.dart';
import '../screens/members/category_overview_screen.dart';
import '../screens/members/member_profile_screen.dart';
import '../screens/shell/main_scaffold.dart';
import '../screens/splash/splash_screen.dart';

/// Router configuration for YMM-MS using GoRouter.
///
/// CRITICAL: Role-Based Navigation Logic
///
/// The router implements the following redirect logic:
///
/// 1. **Unauthenticated Users**:
///    - If trying to access protected routes → Redirect to Login
///
/// 2. **Authenticated Users with 'pending' status**:
///    - Redirect to Awaiting Approval screen
///
/// 3. **Authenticated Users with 'approved' status**:
///    - Redirect to unified Dashboard (MainScaffold)
///    - MainScaffold handles role-based navigation internally
///
/// The router uses [refreshListenable] to automatically refresh routes
/// when auth state changes.

/// Provider for the GoRouter configuration.
///
/// This provider watches the auth state and current user to handle
/// redirects based on authentication and authorization status.
final routerProvider = Provider<GoRouter>((ref) {
  // Create a notifier that will trigger router refreshes
  final routerNotifier = RouterNotifier(ref);

  return GoRouter(
    initialLocation: AppConstants.splashPath,
    debugLogDiagnostics: true, // Enable logging in debug mode
    refreshListenable: routerNotifier,
    redirect: routerNotifier.redirect,
    routes: [
      // Splash Screen - Initial loading screen
      GoRoute(
        path: AppConstants.splashPath,
        name: 'splash',
        builder: (context, state) => const SplashScreen(),
      ),

      // Authentication Routes
      GoRoute(
        path: AppConstants.loginPath,
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppConstants.registerPath,
        name: 'register',
        builder: (context, state) => const RegisterScreen(),
      ),

      // Awaiting Approval Screen - For pending users
      GoRoute(
        path: AppConstants.awaitingApprovalPath,
        name: 'awaiting-approval',
        builder: (context, state) => const AwaitingApprovalScreen(),
      ),

      // Main Dashboard - Unified shell for all approved users
      // The MainScaffold handles role-based navigation internally
      GoRoute(
        path: AppConstants.dashboardPath,
        name: 'dashboard',
        builder: (context, state) => const MainScaffold(),
      ),

      // Members Routes - Accessible from MainScaffold
      GoRoute(
        path: '/members/board',
        name: 'members-board',
        builder: (context, state) => const CategoryOverviewScreen(),
      ),
      GoRoute(
        path: '/members/:memberId',
        name: 'member-profile',
        builder: (context, state) {
          final memberId = state.pathParameters['memberId']!;
          return MemberProfileScreen(memberId: memberId);
        },
      ),

      // Events Routes
      GoRoute(
        path: '/events',
        name: 'events',
        builder: (context, state) => const EventsListScreen(),
      ),
      GoRoute(
        path: '/events/:eventId/attendance',
        name: 'event-attendance',
        builder: (context, state) {
          final eventId = state.pathParameters['eventId']!;
          return AttendanceTakingScreen(eventId: eventId);
        },
      ),
      GoRoute(
        path: '/events/:eventId/report',
        name: 'event-report',
        builder: (context, state) {
          final eventId = state.pathParameters['eventId']!;
          return EventReportScreen(eventId: eventId);
        },
      ),
    ],

    // Error page for unknown routes
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              'Page not found',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              state.uri.toString(),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => context.go(AppConstants.loginPath),
              child: const Text('Go to Login'),
            ),
          ],
        ),
      ),
    ),
  );
});

/// RouterNotifier handles route refresh and redirect logic.
///
/// This class extends ChangeNotifier to notify GoRouter when
/// the auth state changes, triggering a route refresh.
class RouterNotifier extends ChangeNotifier {
  final Ref _ref;
  bool _isLoading = true;
  bool _isAuth = false;
  AppUser? _currentUser;

  RouterNotifier(this._ref) {
    // Listen to auth state changes
    _ref.listen(authStateChangesProvider, (previous, next) {
      final wasLoading = _isLoading;
      final isAuth = next.value != null;

      _isLoading = next.isLoading && !next.hasValue;
      _isAuth = isAuth;

      // Notify if loading state changed OR auth state changed
      if (wasLoading != _isLoading || isAuth != _isAuth) {
        notifyListeners();
      }
    });

    // Listen to current user changes (for status/role updates)
    _ref.listen(currentAppUserProvider, (previous, next) {
      final user = next.value;
      if (user != _currentUser) {
        _currentUser = user;
        notifyListeners();
      }
    });
  }

  /// CRITICAL: Main redirect logic that determines where users should go.
  ///
  /// This method is called on every navigation and checks:
  /// 1. Auth state (logged in or not)
  /// 2. User status (pending, approved, rejected)
  /// 3. User role (admin or monitor)
  ///
  /// Returns the path to redirect to, or null if no redirect is needed.
  String? redirect(BuildContext context, GoRouterState state) {
    final authState = _ref.read(authStateChangesProvider);
    final currentUserState = _ref.read(currentAppUserProvider);

    final currentPath = state.matchedLocation;

    // List of public routes that don't require authentication
    const publicRoutes = [
      AppConstants.loginPath,
      AppConstants.registerPath,
      AppConstants.splashPath,
    ];
    final isPublicRoute = publicRoutes.contains(currentPath);

    // ────────────────────────────────────────────────────────────────────────
    // STEP 1: Check if we're still loading auth state
    // ────────────────────────────────────────────────────────────────────────
    // Note: We check hasValue instead of just isLoading because
    // StreamProvider can be in a loading state even when it has a value
    if (authState.isLoading && !authState.hasValue) {
      // Show splash while loading
      if (currentPath != AppConstants.splashPath) {
        return AppConstants.splashPath;
      }
      return null;
    }

    // ────────────────────────────────────────────────────────────────────────
    // STEP 2: Handle unauthenticated users
    // ────────────────────────────────────────────────────────────────────────
    final firebaseUser = authState.value;
    if (firebaseUser == null) {
      // User is not authenticated
      // If on splash or any protected route, redirect to login
      if (currentPath == AppConstants.splashPath) {
        return AppConstants.loginPath;
      }
      // If trying to access a protected route, redirect to login
      if (!isPublicRoute) {
        return AppConstants.loginPath;
      }
      // Allow access to login/register
      return null;
    }

    // ────────────────────────────────────────────────────────────────────────
    // STEP 3: User is authenticated, check Firestore user document
    // ────────────────────────────────────────────────────────────────────────
    if (currentUserState.isLoading) {
      // Still loading user document, show splash
      if (currentPath != AppConstants.splashPath) {
        return AppConstants.splashPath;
      }
      return null;
    }

    final appUser = currentUserState.value;

    // If user document doesn't exist yet (rare edge case)
    if (appUser == null) {
      // Stay on splash while we wait for the document
      if (currentPath != AppConstants.splashPath) {
        return AppConstants.splashPath;
      }
      return null;
    }

    // ────────────────────────────────────────────────────────────────────────
    // STEP 4: Check user status and redirect accordingly
    // ────────────────────────────────────────────────────────────────────────

    // If user is on a public route (login/register) and is authenticated,
    // redirect them to the appropriate dashboard
    if (isPublicRoute) {
      return _getRedirectPathForUser(appUser);
    }

    // ────────────────────────────────────────────────────────────────────────
    // STEP 5: Handle pending users
    // ────────────────────────────────────────────────────────────────────────
    if (appUser.isPending) {
      // Pending users can only access the awaiting approval screen
      if (currentPath != AppConstants.awaitingApprovalPath) {
        return AppConstants.awaitingApprovalPath;
      }
      return null;
    }

    // ────────────────────────────────────────────────────────────────────────
    // STEP 6: Handle approved users - Route to unified dashboard
    // ────────────────────────────────────────────────────────────────────────
    if (appUser.isApproved) {
      // If user is on awaiting approval screen or splash, redirect to dashboard
      if (currentPath == AppConstants.awaitingApprovalPath ||
          currentPath == AppConstants.splashPath) {
        return AppConstants.dashboardPath;
      }
    }

    // ────────────────────────────────────────────────────────────────────────
    // STEP 7: Handle rejected users (future feature)
    // ────────────────────────────────────────────────────────────────────────
    if (appUser.status == UserStatus.rejected) {
      // For now, treat rejected users like pending users
      // In the future, this could go to a "Account Rejected" screen
      if (currentPath != AppConstants.awaitingApprovalPath) {
        return AppConstants.awaitingApprovalPath;
      }
      return null;
    }

    // No redirect needed
    return null;
  }

  /// Returns the appropriate redirect path for an authenticated user.
  String _getRedirectPathForUser(AppUser user) {
    if (user.isPending) {
      return AppConstants.awaitingApprovalPath;
    }
    if (user.status == UserStatus.rejected) {
      return AppConstants.awaitingApprovalPath;
    }
    return AppConstants.dashboardPath;
  }
}
