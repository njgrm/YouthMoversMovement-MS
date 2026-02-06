# YMM-MS Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.4.0] - 2026-02-03 17:00

### Added

#### App Icon Configuration
- Added `flutter_launcher_icons` package to generate proper app icons from YMMLogo.png
- Configured for both Android and iOS with adaptive icon support
- Configured adaptive icon background: #070908 (primary color)

#### Category Description Display
- Category dropdown now shows description below the fullTag for better context
- Member profile screen now shows category description below the tag chip

#### Member Profile Photos
- **New Dependencies:**
  - `firebase_storage: ^13.3.4` for cloud image storage
  - `image_picker: ^1.1.2` for camera/gallery access
  - `flutter_image_compress: ^2.3.0` for reducing file size
  - `path_provider: ^2.1.5` and `path: ^1.9.1` for file handling

- **ImageUploadService** (`lib/services/image_upload_service.dart`)
  - Pick images from camera or gallery
  - Compress images to ~100KB max to stay within Firebase free tier (1GB limit)
  - Target: 400px max dimension, 70% JPEG quality
  - Upload to Firebase Storage at `member_photos/{memberId}/{timestamp}.jpg`
  - Delete old photos when replaced

- **Member Model** - Added `photoUrl` field for storing photo URLs

- **MemberFormDialog** - Added photo picker with:
  - Circular avatar preview showing current/new photo
  - Camera icon overlay to indicate tap-to-change
  - Bottom sheet with Camera/Gallery/Remove options
  - Loading indicator during compression
  - Initials fallback when no photo

- **MemberProfileScreen** - Avatar now displays photo from URL if available

- **MembersListScreen** - List items show member photos in avatar

---

## [0.3.2] - 2026-02-03 16:30

### Fixed

- **Dropdown Duplicate Value Error** - Removed divider `DropdownMenuItem` from category dropdown that was causing duplicate null values, fixing "widget.items where value == widget.value length == 1" assertion failure
- **Firestore Composite Index Error** - Changed pending/approved user queries to sort client-side instead of using `orderBy`, avoiding the need for composite index (status + createdAt). Added comments for future index creation.

---

## [0.3.1] - 2026-02-03 16:15

### Fixed

- **StateProvider Import** - Added `flutter_riverpod/legacy.dart` import for `StateProvider` which was moved to legacy package in Riverpod 3.x
- **DropdownButtonFormField Deprecation** - Added ignore comment for controlled `value` property deprecation warning (valid pattern for controlled state)

---

## [0.3.0] - 2026-02-03 16:00

### Added - Phase 2 Continued: Data Management Layer

#### Part A: Category Management (Admin Only)

- **Category Model** (`lib/models/category.dart`)
  - Fields: `id`, `prefix` (nullable), `value`, `description`, `createdAt`
  - `fullTag` getter combining prefix + value (e.g., 'CHMSU-A. A')
  - `displayName` alias for fullTag

- **CategoryManagerScreen** (`lib/screens/admin/category_manager_screen.dart`)
  - Full CRUD for categories
  - List view with prefix/value/description display
  - FAB to add new category
  - Edit and delete via popup menu
  - Form dialog with prefix (optional), value (required), description (required)
  - Live preview of fullTag in form

- **CategoryRepository** (`lib/repositories/category_repository.dart`)
  - Updated to use new Category model with prefix/value fields
  - `streamCategories()`, `getCategory()`, `createCategory()`, `updateCategory()`, `deleteCategory()`

#### Part B: Member Management (Shared)

- **Member Model** (`lib/models/member.dart`)
  - Fields: `id`, `firstName`, `lastName`, `school`, `categoryId` (nullable), `stats`, `createdAt`, `updatedAt`
  - `MemberStats` class for attendance statistics (placeholder for Phase 3)
  - Helper getters: `fullName`, `initials`
  - `clearCategory()` method for removing category assignment

- **MemberRepository** (`lib/repositories/member_repository.dart`)
  - Full CRUD operations for members
  - `streamMembers()`, `streamMembersWithSearch()`, `streamMembersByCategory()`
  - `createMember()`, `updateMember()`, `updateMemberCategory()`, `deleteMember()`
  - Search provider for filtering by name/school

- **MembersListScreen** (`lib/screens/members/members_list_screen.dart`)
  - Search bar with real-time filtering
  - List items showing name, school, and category tag (colored chip)
  - Tap to open MemberProfileScreen
  - FAB to add new member

- **MemberProfileScreen** (`lib/screens/members/member_profile_screen.dart`)
  - Header with avatar (initials) and full name
  - Category tag display
  - Stats card with Total Events, Present, Absent counts (placeholder)
  - Attendance percentage progress bar
  - Member details card
  - Edit button (opens form dialog)
  - Delete with confirmation

- **MemberFormDialog** (`lib/screens/members/member_form_dialog.dart`)
  - Form with First Name, Last Name, School fields
  - Category picker dropdown streaming from Firestore
  - "No Category" option at top of dropdown
  - Quick "Clear Category" button

#### UI Updates

- **Splash Screen** - Now uses YMMLogo.png from assets folder
- **Assets** - Added assets/ folder declaration to pubspec.yaml
- **Admin Console** - Categories tab now links to full CategoryManagerScreen with "Manage" button

### Changed

- Updated Category model from simple name/description to prefix/value/description with fullTag
- MainScaffold now uses MembersListScreen instead of placeholder

### Fixed

- Router redirect logic for auth loading state
- Removed debug prints from router and auth repository

---

## [0.2.0] - 2026-02-03 14:30

### Added - Phase 2: Dashboard Wrapper & User Management

#### Navigation Shell
- **MainScaffold** (`lib/screens/shell/main_scaffold.dart`)
  - Responsive navigation shell that adapts to screen size
  - **Phone** (width < 600): BottomNavigationBar
  - **Tablet** (width >= 600): NavigationRail with extended mode at 800px
  - Destinations:
    - Events (Home icon) - Visible to all approved users
    - Members (People icon) - Visible to all approved users
    - Admin Console (Shield icon) - **ONLY visible if user.role == 'admin'**
  - User role badge displayed in app bar
  - Sign out button in navigation

#### Admin Console
- **AdminConsoleScreen** (`lib/screens/admin/admin_console_screen.dart`)
  - Tab-based interface with two tabs
  - **Tab 1: Pending Requests**
    - Streams users where `status == 'pending'` from Firestore
    - Approve button (updates status to 'approved')
    - Reject button with confirmation dialog (updates status to 'rejected')
    - Responsive: ListView on phone, DataTable on tablet
    - Loading states and error handling with SnackBar feedback
  - **Tab 2: Categories**
    - Lists all categories from Firestore
    - Empty state with "Add Category" placeholder button
    - Category cards with name and description

#### Repositories
- **UserRepository** (`lib/repositories/user_repository.dart`)
  - `streamPendingUsers()` - Real-time stream of pending users
  - `streamApprovedUsers()` - Real-time stream of approved users
  - `approveUser(userId)` - Updates user status to 'approved'
  - `rejectUser(userId)` - Updates user status to 'rejected'
  - Riverpod providers: `userRepositoryProvider`, `pendingUsersProvider`

- **CategoryRepository** (`lib/repositories/category_repository.dart`)
  - `streamCategories()` - Real-time stream of categories
  - `createCategory()`, `updateCategory()`, `deleteCategory()` - CRUD operations
  - Category model with id, name, description, createdAt
  - Riverpod providers: `categoryRepositoryProvider`, `categoriesProvider`

#### Placeholder Screens
- **EventsScreen** (`lib/screens/events/events_screen.dart`) - Coming in Phase 3
- **MembersScreen** (`lib/screens/members/members_screen.dart`) - Coming in Phase 3

### Changed
- Unified dashboard routing: Replaced separate admin/monitor dashboard routes
  with single `/dashboard` route using MainScaffold
- Updated `AppConstants` to use `dashboardPath` instead of role-specific paths
- Simplified router redirect logic for approved users

### Removed
- Deleted old `AdminDashboardScreen` and `MonitorDashboardScreen`
- Removed role-specific dashboard routing logic (now handled by MainScaffold)

---

## [0.1.0] - 2026-02-03 10:30

### Added - Phase 1: Authentication & Routing

#### Core Setup
- Created Flutter project with Firebase dependencies
- Added core packages: `firebase_core`, `firebase_auth`, `cloud_firestore`
- Added navigation: `go_router` (v17.1.0)
- Added state management: `flutter_riverpod` (v3.2.0)
- Added UI utilities: `google_fonts`

#### Models
- **AppUser Model** (`lib/models/app_user.dart`)
  - Fields: `uid`, `email`, `displayName`, `role`, `status`, `createdAt`
  - Enums: `UserRole` (admin, monitor), `UserStatus` (pending, approved, rejected)
  - Factory constructors for Firestore and Map parsing
  - Helper getters: `isApproved`, `isPending`, `isAdmin`, `isMonitor`

#### Repositories
- **AuthRepository** (`lib/repositories/auth_repository.dart`)
  - Sign In with email/password
  - Sign Up with email/password (creates Firestore doc with 'pending' status)
  - Sign Out functionality
  - Get/Stream AppUser from Firestore
  - Password reset email support
  - Custom `AuthException` with user-friendly error messages
  - Riverpod providers: `authRepositoryProvider`, `authStateChangesProvider`, `currentAppUserProvider`

#### Theme & Constants
- **AppTheme** (`lib/core/theme/app_theme.dart`)
  - Primary color: #070908 (Dark/Black)
  - Secondary/Background: #fefefe (Off-white)
  - Poppins font via Google Fonts
  - Material 3 design system
  - Custom button, input, card, and snackbar themes
- **AppConstants** (`lib/core/constants/app_constants.dart`)
  - Route paths, collection names, validation rules
  - Animation durations, error messages

#### Screens
- **LoginScreen** (`lib/screens/auth/login_screen.dart`)
  - Clean UI with email/password fields
  - Form validation
  - Loading state with progress indicator
  - Error feedback via SnackBar
  - Responsive design for phone/tablet

- **RegisterScreen** (`lib/screens/auth/register_screen.dart`)
  - Full name, email, password, confirm password fields
  - Auto-sets status to 'pending' on registration
  - Form validation with password confirmation
  - Success message on account creation

- **AwaitingApprovalScreen** (`lib/screens/auth/awaiting_approval_screen.dart`)
  - Informative pending status display
  - Sign out option
  - Auto-refreshes when status changes

- **AdminDashboardScreen** (`lib/screens/dashboard/admin_dashboard_screen.dart`)
  - Welcome message with user name
  - Grid of dashboard cards (placeholder for Phase 2 features)
  - Responsive 2-column (phone) / 3-column (tablet) grid

- **MonitorDashboardScreen** (`lib/screens/dashboard/monitor_dashboard_screen.dart`)
  - Welcome message with user name
  - Grid of quick-action cards
  - Color-coded icons for different actions

- **SplashScreen** (`lib/screens/splash/splash_screen.dart`)
  - App logo and name
  - Loading indicator

#### Router
- **AppRouter** (`lib/router/app_router.dart`)
  - **CRITICAL**: Role-based redirect logic:
    1. Unauthenticated → Login screen
    2. Authenticated + Pending → Awaiting Approval screen
    3. Authenticated + Approved + Admin → Admin Dashboard
    4. Authenticated + Approved + Monitor → Monitor Dashboard
  - `RouterNotifier` class for reactive navigation updates
  - `refreshListenable` integration with auth state
  - Role guards preventing cross-role dashboard access
  - Detailed inline comments explaining each redirect step

#### Configuration
- **main.dart** - App entry point with Firebase initialization
- **firebase_options.dart** - Placeholder Firebase configuration (requires setup)

### Notes
- Firebase configuration placeholders need to be replaced with actual values
- Run `flutterfire configure` to auto-generate proper Firebase options
- Firestore security rules should be configured in Firebase Console

---

## Upcoming

### [0.2.0] - Planned
#### Features - Phase 2 (Data Management)
- **Category System:**
  - `Category` model (id, prefix, value, description).
  - Admin-only "Category Manager" (Create/Delete).
  - Support for "School Prefix" logic (e.g., CHMSU-A).
- **Member Management:**
  - `Member` model with *optional* `categoryId`.
  - "Member Directory" with search and filters.
  - "Member Profile" view with attendance statistics (Present/Absent counts).
  - Edit functionality to easily re-assign categories.

#### Features - Phase 3 (Events & Attendance)
- **Event Management:** Create/Edit events.
- **Attendance Interface:**
  - Bulk attendance taking (Manual toggle).
  - Real-time updates to member statistics.