/// Application-wide constants for YMM-MS.
class AppConstants {
  // Private constructor to prevent instantiation
  AppConstants._();

  // App Info
  static const String appName = 'YMM Management System';
  static const String appVersion = '1.0.0';

  // Route paths
  static const String splashPath = '/splash';
  static const String loginPath = '/login';
  static const String registerPath = '/register';
  static const String awaitingApprovalPath = '/awaiting-approval';
  static const String dashboardPath =
      '/dashboard'; // Unified dashboard for all approved users

  // Firestore collections
  static const String usersCollection = 'users';
  static const String eventsCollection = 'events';
  static const String membersCollection = 'members';
  static const String attendanceCollection = 'attendance';
  static const String categoriesCollection = 'categories';

  // Validation
  static const int minPasswordLength = 6;
  static const int maxNameLength = 50;
  static const int maxEmailLength = 100;

  // Animation durations (in milliseconds)
  static const int shortAnimationDuration = 200;
  static const int mediumAnimationDuration = 400;
  static const int longAnimationDuration = 600;

  // Error messages
  static const String genericErrorMessage =
      'Something went wrong. Please try again.';
  static const String networkErrorMessage =
      'Please check your internet connection.';
  static const String sessionExpiredMessage =
      'Your session has expired. Please log in again.';
}
