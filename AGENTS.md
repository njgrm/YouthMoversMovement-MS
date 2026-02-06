# AGENT CONTEXT: Youth Movers' Movement - Management System (YMM-MS)

## 1. Project Overview
**App Name:** Youth Movers' Movement - Management System
**Tech Stack:** Flutter (Dart), Firebase Auth, Cloud Firestore.
**Target Devices:** Responsive Mobile (Phones) and Tablet.
**Primary Color:** #070908 (Dark/Black)
**Secondary/Background:** #fefefe (Off-white)

## 2. Core Architecture & Logic
- **User Types:**
  1. **AppUser (Auth):** These are Admins and Monitors. They have email/password and log in.
  2. **Member (Data):** These are the Youth. They **DO NOT** have accounts. They are just records in the database (First Name, Last Name, Category).
- **Auth Flow:** Single Login Screen.
- **Roles:**
  - **Admin:** Can approve new monitors, create categories, and do everything a Monitor can do.
  - **Monitor:** Can create events, register members, and take attendance.
- **Registration Logic:**
  - Users sign up as "Monitors" by default.
  - Firestore Rule enforces `status: 'pending'` on creation.
  - **CRITICAL:** New users cannot write to the DB unless they set status='pending'.
- **Attendance Logic:**
  - **Manual Entry (Option B):** Search/Select member -> Toggle Status -> Save.
  - **Storage:** Flat 'attendance' collection for easier querying.

## 3. UI/UX Design Principles
- **Modern & Clean:** Use generous whitespace. Avoid clutter.
- **Responsive:** Use `flutter_screenutil` or `LayoutBuilder` to adapt grids.
  - *Phone:* List views, single columns.
  - *Tablet:* Data tables, split views (List on left, Details on right).
- **Feedback:** All actions (save, delete, update) must show a SnackBar or Toast.

## 4. Recommended Libraries (check context7 MCP for up-to-date documentations)
- `go_router`: For handling role-based redirects.
- `flutter_riverpod`: For state management.
- `cloud_firestore_odm` or `json_serializable`: For type-safe models.
- `google_fonts`: Use 'Poppins' or 'Inter' for a clean look.
- `data_table_2`: For sticky headers and responsive tables on tablets.
- `intl`: For date formatting.

## 5. Development Rules (Strict)
1. **Change Log:** You must maintain a virtual `CHANGELOG.md`. After every code generation or major change, output a snippet appending the change with a timestamp (YYYY-MM-DD HH:mm).
2. **Null Safety:** All code must be strictly null-safe.
3. **Error Handling:** Never leave empty catch blocks. Always show UI feedback on error.
4. **Comments:** Comment complex logic, especially the Role Guard in the router.

## Firestore Rules:
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    
    // --- HELPERS ---
    
    function isSignedIn() { return request.auth != null; }
    
    // Get the user's document from the 'users' collection
    function getUserData() { 
      return get(/databases/$(database)/documents/users/$(request.auth.uid)).data; 
    }
    
    // Check if the user has the 'admin' role
    function isAdmin() { 
      return isSignedIn() && getUserData().role == 'admin'; 
    }

    // Check if user is Approved AND (Monitor OR Admin)
    function isMonitor() { 
      return isSignedIn() 
        && getUserData().status == 'approved' // MUST be approved to act
        && (getUserData().role == 'monitor' || getUserData().role == 'admin'); 
    }

    // --- RULES ---

    // 1. USERS COLLECTION (The Admins & Monitors)
    match /users/{userId} {
      // Any signed-in user can read (needed to check roles)
      allow read: if isSignedIn();
      
      // CREATE: Allow a user to create THEIR OWN account during signup
      // We enforce that they must set themselves as 'pending' and 'monitor' initially
      allow create: if request.auth.uid == userId 
        && request.resource.data.status == 'pending'
        && request.resource.data.role == 'monitor';

      // UPDATE: Only Admins can update (e.g. approve users)
      // Exception: Users can update their own non-sensitive data (optional, but let's keep it strict for now)
      allow update: if isAdmin(); 
    }

    // 2. MEMBERS COLLECTION (The Youth - DATA ONLY)
    // No login logic here. These are just records.
    match /members/{memberId} {
      allow read, write: if isMonitor();
    }

    // 3. EVENTS COLLECTION
    match /events/{eventId} {
      allow read, write: if isMonitor();
    }

    // 4. ATTENDANCE COLLECTION
    match /attendance/{attendanceId} {
      allow read, write: if isMonitor();
    }
    
    // 5. CATEGORIES COLLECTION
    match /categories/{categoryId} {
      allow read: if isSignedIn();
      allow write: if isAdmin(); // Only Admins can define the categories
    }
  }
}