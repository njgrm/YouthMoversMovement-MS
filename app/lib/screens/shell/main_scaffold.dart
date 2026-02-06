import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../repositories/auth_repository.dart';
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
    return Scaffold(
      appBar: _buildAppBar(user),
      body: destinations[_selectedIndex].screen,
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
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                ),
                child: const Center(
                  child: Text(
                    'YMM',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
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
                    onPressed: () async {
                      final authRepository = ref.read(authRepositoryProvider);
                      await authRepository.signOut();
                    },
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

  /// Builds the app bar for phone layout.
  PreferredSizeWidget _buildAppBar(AppUser? user) {
    return AppBar(
      title: const Text('YMM Management'),
      actions: [
        if (user != null)
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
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
          onPressed: () async {
            final authRepository = ref.read(authRepositoryProvider);
            await authRepository.signOut();
          },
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
          bottom: BorderSide(color: Colors.grey.shade200, width: 1),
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
