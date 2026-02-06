import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/adaptive_modal.dart';
import '../../models/app_user.dart';
import '../../repositories/auth_repository.dart';
import '../../services/connectivity_service.dart';
import '../admin/admin_console_screen.dart';
import '../events/events_screen.dart';
import '../members/members_list_screen.dart';

/// Navigation destination data class.
class NavDestination {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget screen;
  final bool adminOnly;

  const NavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.screen,
    this.adminOnly = false,
  });
}

/// Main scaffold widget that provides responsive navigation.
///
/// Adapts based on screen size:
/// - **Phone** (width < 600): Uses BottomNavigationBar
/// - **Tablet** (width >= 600): Uses NavigationRail
///
/// Navigation destinations:
/// - Events (visible to all)
/// - Members (visible to all)
/// - Admin Console (visible ONLY if user.role == 'admin')
class MainScaffold extends ConsumerStatefulWidget {
  const MainScaffold({super.key});

  @override
  ConsumerState<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends ConsumerState<MainScaffold> {
  int _selectedIndex = 0;

  /// All possible navigation destinations.
  /// Admin Console is conditionally shown based on user role.
  List<NavDestination> _getDestinations(AppUser? user) {
    final destinations = <NavDestination>[
      const NavDestination(
        label: 'Events',
        icon: Icons.event_outlined,
        selectedIcon: Icons.event,
        screen: EventsScreen(),
      ),
      const NavDestination(
        label: 'Members',
        icon: Icons.people_outline,
        selectedIcon: Icons.people,
        screen: MembersListScreen(),
      ),
    ];

    // Only add Admin Console if user is an admin
    if (user?.isAdmin == true) {
      destinations.add(
        const NavDestination(
          label: 'Admin',
          icon: Icons.admin_panel_settings_outlined,
          selectedIcon: Icons.admin_panel_settings,
          screen: AdminConsoleScreen(),
          adminOnly: true,
        ),
      );
    }

    return destinations;
  }

  void _onDestinationSelected(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentUserAsync = ref.watch(currentAppUserProvider);
    final size = MediaQuery.of(context).size;
    final isTablet = size.width >= 600;

    return currentUserAsync.when(
      data: (user) {
        final destinations = _getDestinations(user);

        // Ensure selected index is valid
        if (_selectedIndex >= destinations.length) {
          _selectedIndex = 0;
        }

        return isTablet
            ? _buildTabletLayout(user, destinations)
            : _buildPhoneLayout(user, destinations);
      },
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stack) =>
          Scaffold(body: Center(child: Text('Error loading user: $error'))),
    );
  }

  /// Builds the phone layout with BottomNavigationBar.
  Widget _buildPhoneLayout(AppUser? user, List<NavDestination> destinations) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        // Show confirmation to exit app
        final shouldExit = await showExitConfirmation(context);
        if (shouldExit && mounted) {
          // Exit app
          if (Platform.isAndroid) {
            SystemNavigator.pop();
          } else if (Platform.isIOS) {
            exit(0);
          }
        }
      },
      child: Scaffold(
        appBar: _buildAppBar(user),
        body: Column(
          children: [
            // Offline banner
            _OfflineBanner(),
            // Main content
            Expanded(child: destinations[_selectedIndex].screen),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _onDestinationSelected,
          destinations: destinations
              .map(
                (dest) => NavigationDestination(
                  icon: Icon(dest.icon),
                  selectedIcon: Icon(dest.selectedIcon),
                  label: dest.label,
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  /// Builds the tablet layout with NavigationRail.
  Widget _buildTabletLayout(AppUser? user, List<NavDestination> destinations) {
    return Scaffold(
      body: Row(
        children: [
          // Navigation Rail
          NavigationRail(
            selectedIndex: _selectedIndex,
            onDestinationSelected: _onDestinationSelected,
            extended: MediaQuery.of(context).size.width >= 800,
            minWidth: 72,
            minExtendedWidth: 180,
            leading: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppTheme.spacingMedium,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                child: Image.asset(
                  'assets/YMMLogo.png',
                  width: 120,
                  height: 120,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            trailing: Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(
                    bottom: AppTheme.spacingMedium,
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.logout),
                    tooltip: 'Sign Out',
                    onPressed: () => _handleLogout(),
                  ),
                ),
              ),
            ),
            destinations: destinations
                .map(
                  (dest) => NavigationRailDestination(
                    icon: Icon(dest.icon),
                    selectedIcon: Icon(dest.selectedIcon),
                    label: Text(dest.label),
                  ),
                )
                .toList(),
          ),

          // Vertical Divider
          const VerticalDivider(thickness: 1, width: 1),

          // Main Content
          Expanded(
            child: Column(
              children: [
                // Offline banner
                _OfflineBanner(),
                // App Bar for tablet
                _buildTabletAppBar(user),

                // Screen Content
                Expanded(child: destinations[_selectedIndex].screen),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Handles logout with confirmation dialog.
  Future<void> _handleLogout() async {
    final shouldLogout = await showLogoutConfirmation(context);
    if (shouldLogout && mounted) {
      final authRepository = ref.read(authRepositoryProvider);
      await authRepository.signOut();
    }
  }

  /// Builds the app bar for phone layout.
  PreferredSizeWidget _buildAppBar(AppUser? user) {
    return AppBar(
      titleSpacing: 0,
      title: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 8),
            child: Image.asset(
              'assets/YMMLogo.png',
              height: 32,
              width: 32,
              fit: BoxFit.contain,
            ),
          ),
          const Text('YMM Management'),
        ],
      ),
      actions: [
        if (user != null)
          Padding(
            padding: const EdgeInsets.only(left: 10.0, right: 10.0),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.spacingSmall,
                  vertical: AppTheme.spacingXSmall,
                ),
                decoration: BoxDecoration(
                  color: user.isAdmin
                      ? AppTheme.primaryColor.withValues(alpha: 0.1)
                      : Colors.blue.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                ),
                child: Text(
                  user.isAdmin ? 'Admin' : 'Monitor',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: user.isAdmin ? AppTheme.primaryColor : Colors.blue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        IconButton(
          icon: const Icon(Icons.logout),
          tooltip: 'Sign Out',
          onPressed: _handleLogout,
        ),
      ],
    );
  }

  /// Builds the app bar for tablet layout.
  Widget _buildTabletAppBar(AppUser? user) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingMedium),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade300, width: 1),
        ),
      ),
      child: Row(
        children: [
          Text(
            'YMM Management System',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Spacer(),
          if (user != null) ...[
            // User role badge
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.spacingSmall,
                vertical: AppTheme.spacingXSmall,
              ),
              decoration: BoxDecoration(
                color: user.isAdmin
                    ? AppTheme.primaryColor.withValues(alpha: 0.1)
                    : Colors.blue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
              ),
              child: Text(
                user.isAdmin ? 'Admin' : 'Monitor',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: user.isAdmin ? AppTheme.primaryColor : Colors.blue,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: AppTheme.spacingSmall),
            // User name
            Text(
              user.displayName,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ],
      ),
    );
  }
}

/// Banner that shows when the app is offline.
/// Displays sync status and allows manual refresh.
class _OfflineBanner extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connectivityAsync = ref.watch(connectivityStatusProvider);

    return connectivityAsync.when(
      data: (status) {
        if (status == ConnectivityStatus.online) {
          return const SizedBox.shrink();
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: status == ConnectivityStatus.syncing
              ? Colors.blue.shade100
              : Colors.orange.shade100,
          child: Row(
            children: [
              Icon(
                status == ConnectivityStatus.syncing
                    ? Icons.sync
                    : Icons.cloud_off,
                size: 18,
                color: status == ConnectivityStatus.syncing
                    ? Colors.blue.shade700
                    : Colors.orange.shade700,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  status == ConnectivityStatus.syncing
                      ? 'Syncing data...'
                      : 'You\'re offline. Changes will sync when connected.',
                  style: TextStyle(
                    fontSize: 12,
                    color: status == ConnectivityStatus.syncing
                        ? Colors.blue.shade700
                        : Colors.orange.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (status == ConnectivityStatus.offline)
                TextButton(
                  onPressed: () {
                    ref.read(connectivityServiceProvider).checkNow();
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 32),
                  ),
                  child: Text(
                    'Retry',
                    style: TextStyle(
                      color: Colors.orange.shade800,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }
}
