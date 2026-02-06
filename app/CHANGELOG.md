# YMM-MS Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.7.3] - 2026-02-04 23:45

### Improved - Past Event Editing & Members Filter Layout

#### Event Report Screen (`lib/screens/events/event_report_screen.dart`)

- **Edit Mode for Past Events**: Admins can now edit attendance records for past events
  - Toggle edit mode via Edit button in AppBar (admin only)
  - Orange banner indicates when in edit mode
  - Tap member rows to toggle present/absent status
  - Visual feedback: checkbox icons in edit mode, status badges normally
  - `_toggleAttendance()` method creates/updates attendance records in Firestore

#### Events Screen (`lib/screens/events/events_screen.dart`)

- **History Tab Edit Options**: Past events now show editing capabilities for admins
  - "Edit Attendance" option in popup menu for past events
  - "Edit Records" button alongside "View Report" for quick access
  - Navigates to event report in edit mode

#### Members List Screen (`lib/screens/members/members_list_screen.dart`)

- **Responsive Sort/Filter Layout**:
  - **Phone (< 600px)**: Sorting dropdowns on first row, filters wrap on second row below
  - **Tablet (>= 600px)**: Sorting aligned left, filters aligned right on same row
  - Uses `LayoutBuilder` for responsive breakpoint detection
  - Cleaner visual separation between sorting and filtering controls

## [0.7.2] - 2026-02-04 23:15

### Improved - Members List Responsiveness & Category Filter UX

#### Members List Screen (`lib/screens/members/members_list_screen.dart`)

- **Responsive Filter Bar**: Changed from `SingleChildScrollView` to `Wrap` layout
  - Filters now wrap to multiple rows on smaller phone screens
  - All filter options visible without horizontal scrolling
- **Category Filter Preview**: Filter buttons now show the selected category name
  - Shows category value/fullTag when selected instead of just "General"/"School"
  - Max width constraint (130px) with ellipsis for long names
- **Category Descriptions in Dropdown**: 
  - Each category option shows description below the name
  - Description truncated with ellipsis if too long (single line)
  - Popup menu constrained to 280px max width for readability
- **Compact Inactive Filter**: Replaced `FilterChip` with custom compact button
  - Shorter label "Inactive" instead of "Inactive Only"
  - Consistent styling with other filter buttons

#### Main Scaffold (`lib/screens/shell/main_scaffold.dart`)

- **NavigationRail Logo**: Replaced "YMM" text placeholder with actual logo PNG
  - Uses `assets/YMMLogo.png` with `ClipRRect` for rounded corners
  - Proper 48x48 sizing with cover fit

## [0.7.1] - 2026-02-04 22:30

### Enhanced - Members List Sorting & Filtering

#### Member Repository (`lib/repositories/member_repository.dart`)

- **MemberSortField Enum**: Sort by `firstName`, `lastName`, `school`, `createdAt`, `lastAttended`
- **SortDirection Enum**: `ascending`, `descending`
- **MemberSortOption Class**: Encapsulates sort field and direction with copyWith support
- **MemberFilterOption Class**: Filter by general category, school category, or inactive status
  - `hasActiveFilters` getter to check if any filters are applied
  - `copyWith()` with clear flags for individual filter removal
  - `clear()` method to reset all filters
- **State Providers**:
  - `memberSortOptionProvider`: Default sort by first name ascending (alphabetical)
  - `memberFilterOptionProvider`: Default no filters
- **Helper Functions**:
  - `_sortMembers()`: Applies sorting to member list
  - `_filterMembers()`: Applies category and status filters
- **Updated `filteredMembersProvider`**: Now applies search, filter, AND sort in sequence

#### Members List Screen (`lib/screens/members/members_list_screen.dart`)

- **MemberSortFieldExtension**: Added `displayName` and `icon` getters for UI
- **Sort/Filter Bar Widget** (`_buildSortFilterBar`):
  - Positioned below search bar
  - Horizontal scrollable row for mobile responsiveness
  - Visual divider between sort and filter options
- **Sort Controls**:
  - `_buildSortDropdown()`: Dropdown to select sort field with icons
  - `_buildSortDirectionToggle()`: Toggle button for Asc/Desc with arrow icons
- **Filter Controls** (`_buildFilterChips`):
  - General Category dropdown filter (for categories without prefix)
  - School Category dropdown filter (for categories with prefix)
  - "Inactive Only" filter chip toggle
- **Category Filter Button** (`_buildCategoryFilterButton`):
  - PopupMenuButton with category list
  - Visual highlight when filter is active
  - "All" option to clear filter
- **Active Filters Display** (`_buildActiveFilters`):
  - Shows removable chips for each active filter
  - "Clear All" button to reset all filters at once
- **Active Filter Chip** (`_buildActiveFilterChip`):
  - Compact chip with icon, label, and delete button

## [0.7.0] - 2026-02-04 18:00

### Added - Phase 3: Events & Attendance System

#### Event Model (`lib/models/event.dart`)

- **Event Class**: Complete event model with:
  - `id`, `title`, `description`, `type` (enum)
  - `startTime`, `endTime` (DateTime)
  - `createdAt`, `createdBy` for audit
  - `isCompleted` getter: Returns true 2 hours after endTime
  - `isOngoing` getter: Returns true if currently happening
  - `isUpcoming` getter: Returns true if not started yet
- **EventType Enum**: `fellowship`, `event`, `outreach`, `training`, `meeting`, `other`
  - Each type has `value`, `label`, and `emoji`

#### Attendance Model (`lib/models/attendance.dart`)

- **AttendanceRecord Class**: Record for member presence at event
- **AttendanceStatus Enum**: `present`, `unmarked`, `absent`
- **Implicit Absent Strategy**:
  - Record EXISTS = Member is PRESENT
  - No record + event incomplete = UNMARKED
  - No record + event complete = ABSENT (auto-absent)

#### Event Repository (`lib/repositories/event_repository.dart`)

- CRUD operations for events collection
- Providers: `allEventsProvider`, `upcomingEventsProvider`, `pastEventsProvider`, `eventByIdProvider`
- Firestore queries with proper indexing

#### Attendance Repository (`lib/repositories/attendance_repository.dart`)

- `markPresent()`: Creates attendance record with composite ID
- `markAbsent()`: Deletes attendance record (implicit absent)
- `toggleAttendance()`: Toggle with return value
- `streamEventAttendance()`: Real-time set of present member IDs
- `streamEventAttendanceCount()`: Real-time count

#### Events Screen (`lib/screens/events/events_screen.dart`)

- Embedded in MainScaffold navigation
- **Tab View**:
  - Upcoming: Events with `endTime > now`
  - History: Events with `endTime <= now`
- **Event Cards** with:
  - Type badge with emoji and color
  - LIVE indicator for ongoing events
  - Attendance count badge
  - Date/time display
  - Edit/Delete menu
  - Action buttons: "Take Attendance" / "View Report"
- **FAB**: Create new event

#### Event Form Dialog (`lib/screens/events/event_form_dialog.dart`)

- Create/Edit event dialog
- Fields: Title, Description, Event Type
- Date picker and dual time pickers (start/end)
- Auto-adjusts end time when start time changes
- Validation for time ordering

#### Attendance Taking Screen (`lib/screens/events/attendance_taking_screen.dart`)

- **Header**: Event title, date, live present counter
- **Filters**:
  - Search bar for member names
  - School prefix chips for quick filtering
- **Member List**:
  - All active members shown
  - Avatar with presence indicator
  - Name with school category tag
  - Toggle switch for presence
- **Optimistic UI**: Immediate visual feedback with background Firestore sync
- **Error Handling**: Reverts on failure with snackbar

#### Event Report Screen (`lib/screens/events/event_report_screen.dart`)

- **Statistics Card**:
  - Event completion status badge
  - Present / Absent / Rate counters
  - Visual progress bar
- **Tab View**: All / Present / Absent
- **Member List**:
  - Status indicator (checkmark/X/clock)
  - Color-coded avatar backgrounds
  - Status badge (Present/Absent/Unmarked)
  - Absent members shown in red when event completed

#### Router Updates (`lib/router/app_router.dart`)

- Added routes:
  - `/events` - Events list screen
  - `/events/:eventId/attendance` - Attendance taking
  - `/events/:eventId/report` - Event report

#### MemberFormDialog Enhancement

- **Description Preview**: Dropdown items now show category description (1-line ellipsed)
- Applies to both General and School category dropdowns

### Firestore Rules Update Required

Add to your Firestore rules:
```javascript
// 4. ATTENDANCE COLLECTION
match /attendance/{attendanceId} {
  allow read, write: if isMonitor();
}

// 5. EVENTS COLLECTION
match /events/{eventId} {
  allow read, write: if isMonitor();
}
```

---

## [0.6.2] - 2026-02-04 17:00

### Fixed - Category Board Responsiveness & Admin Categories Organization

#### Category Board Phone Responsiveness

- **Fixed AppBar Overflow**: Title no longer ellipses on phone screens
- **Phone Controls Bar**: View mode toggle and school filter moved below AppBar on phones
  - Horizontal scrollable chip list for school prefix filter
  - Member count badge (visible/total) shown inline
  - Clean dark themed design matching AppBar
- **Tablet Layout Preserved**: Controls remain in AppBar on tablets (600px+ width)

#### Admin Categories Tab Organization

- **Grouped Layout**: Categories now organized into "School Categories" and "General Categories" sections
- **Section Headers**: Styled headers with icons, titles, and count badges
  - School section: School icon with amber accent color
  - General section: Public icon with blue accent color
- **Consistent Styling**: Card colors match their section theme
- **Sorting**: Categories sorted alphabetically within each section

---

## [0.6.1] - 2026-02-04 16:00

### Added - Category Board Enhancements & UI Improvements

#### MemberFormDialog Improvements

- **Fixed Dropdown Overflow**: Removed category description from inside dropdown items to prevent pixel overflow
- **Grouped School Categories**: School category dropdown now groups items by prefix with section headers
- **Description Display**: Category description now shown below dropdown when selected (instead of inside)
- **Better Selected Item Display**: Uses `selectedItemBuilder` for cleaner selected state display

#### Category Board Major Enhancements

- **View Mode Toggle**: Switch between "General" and "School" category views
  - General mode: Groups members by their `generalCategoryId`
  - School mode: Groups members by their `schoolCategoryId` with optional prefix filter
- **Category Descriptions**: Column headers now display the category description
- **Cross-Category Tags**: Member cards show the "other" category tag
  - In General view: Shows school category tag if assigned
  - In School view: Shows general category tag if assigned
- **Uncategorized Members Section**:
  - Orange banner shows count of members without any category
  - Tap banner to view list of uncategorized members
  - Each card has "Assign" button to quickly add categories
  - Shows success message when all members have at least one category

#### New Providers (category_board_providers.dart)

- `boardViewModeProvider`: State for General vs School view mode
- `uncategorizedMembersProvider`: List of members without any categories
- `uncategorizedMemberCountProvider`: Count of uncategorized members
- `totalMemberCountProvider`: Total count of all members

---

## [0.6.0] - 2026-02-04 14:30

### Added - Dual Category System & Category Manager Improvements

#### Dual Category Support

- **Member Model Breaking Change**: Members can now have TWO categories simultaneously:
  - `generalCategoryId`: For global roles (categories WITHOUT prefix, e.g., "A" for Resident Watchers)
  - `schoolCategoryId`: For fellowship-specific roles (categories WITH prefix, e.g., "CHMSU-A. A")
- **Backward Compatibility Note**: Existing `categoryId` field replaced with dual fields. Database migration may be required.
- **New Member Model Helpers**:
  - `bool get hasAnyCategory` - Returns true if member has either category assigned
  - `List<String> get allCategoryIds` - Returns list of all assigned category IDs
  - `Member clearCategories()` - Clears both category fields

#### Category Manager Enhancements

- **Search Bar**: Filter categories by value, prefix, description, or fullTag
- **Grouped Layout**: Categories grouped by prefix (school categories first, then general)
- **Dynamic Icons**:
  - School categories: School icon with hash-based prefix color
  - General categories: Globe icon with grey color
- **Section Headers**: Show prefix name and category count per group
- **Info Card**: Explains the difference between general and school categories

#### UI Updates Across All Screens

- **MemberFormDialog**: Two separate dropdowns for General and School category selection
- **MemberProfileScreen**: Displays both category chips with distinct styling
- **MembersListScreen**: Shows both category chips in list items
- **CategoryOverviewScreen**: Updated for dual category support
- **Board Providers**: Enhanced grouping logic:
  - With prefix filter: Uses schoolCategoryId only
  - Without filter (All): Prefers schoolCategoryId, falls back to generalCategoryId

### Changed

- `MemberRepository.createMember()` now takes `generalCategoryId` and `schoolCategoryId`
- `MemberRepository.updateMember()` now takes both category fields
- `MemberRepository.updateMemberCategory()` renamed to `updateMemberCategories()`
- `MemberRepository.getMemberCountByCategory()` now checks both category fields

---

## [0.5.0] - 2026-02-04 10:00

### Added - Category Visualization Layer (Kanban Board)

#### Member Model Updates

- Added `DateTime? lastAttended` field for tracking last attendance date
- Added `bool? manualInactiveOverride` field for manual inactive status control
- Added `bool get isLongTermInactive` getter:
  - Returns true if `manualInactiveOverride` is explicitly true
  - Returns true if `lastAttended` is more than 365 days ago
  - Returns false if `manualInactiveOverride` is explicitly false (manual correction)
  - Defaults to automatic calculation if no override is set

#### Category Board Providers (`lib/providers/category_board_providers.dart`)

- `categoryBoardFilterProvider` - State provider for selected school prefix filter
- `uniquePrefixesProvider` - Extracts unique prefixes from categories for filter dropdown
- `membersGroupedByCategoryProvider` - Groups members into 5 category columns (A-E)
- `CategoryColumn` class - Data model for a board column with category and members
- `visibleMemberCountProvider` - Total count of visible members

#### CategoryOverviewScreen (`lib/screens/members/category_overview_screen.dart`)

- **Kanban-style visualization** of members grouped by category (A-E)
- **Responsive layouts:**
  - Phone (width < 600): TabController with 5 swipeable tabs
  - Tablet (width >= 600): Horizontal Row with 5 columns
- **School prefix filter** dropdown in AppBar:
  - "All Schools" option shows all members
  - Filter by specific school prefix (e.g., 'CHMSU-A', 'BCNHS')
- **Category column headers** with color coding:
  - A: Blue, B: Green, C: Orange, D: Purple, E: Teal
- **Member count** displayed in headers and tab labels
- **Empty state** for columns with no members

#### MemberCard Widget (in CategoryOverviewScreen)

- Compact card showing member photo or initials avatar
- Member name with **red text (#E53935)** if `isLongTermInactive`
- Warning icon for inactive members
- School prefix chip (only when "All Schools" filter is active)
- Popup menu with:
  - "Mark as Active/Inactive" toggle for manual override
  - "View Profile" navigation option

#### Navigation Updates

- Added `/members/board` route for CategoryOverviewScreen
- Added `/members/:memberId` route for MemberProfileScreen
- Added Kanban board icon button next to search bar in MembersListScreen
- Updated MembersListScreen to use go_router for navigation

---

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