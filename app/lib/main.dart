import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'firebase_options.dart';
import 'router/app_router.dart';

/// Main entry point for the YMM-MS application.
///
/// Initializes Firebase and sets up the app with:
/// - Riverpod for state management
/// - GoRouter for navigation
/// - Custom theme
/// - Offline-first Firestore persistence
void main() async {
  // Ensure Flutter bindings are initialized
  WidgetsFlutterBinding.ensureInitialized();

  // Configure Google Fonts to work offline
  // This prevents network errors when fonts can't be downloaded
  GoogleFonts.config.allowRuntimeFetching = false;

  // Initialize Firebase
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Configure Firestore for offline persistence
  // This enables the app to work offline and sync when back online
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  // Run the app wrapped in ProviderScope for Riverpod
  runApp(const ProviderScope(child: YMMApp()));
}

/// Root widget for the YMM Management System app.
class YMMApp extends ConsumerWidget {
  const YMMApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Get the router configuration
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,

      // Apply the custom theme
      theme: AppTheme.lightTheme,

      // GoRouter configuration
      routerConfig: router,
    );
  }
}
