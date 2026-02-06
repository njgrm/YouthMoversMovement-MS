import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../repositories/auth_repository.dart';

/// Login screen for YMM-MS.
///
/// Allows users to sign in with email and password.
/// Includes validation and error handling with UI feedback.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _hasCachedSession = false;
  String? _cachedUserEmail;

  @override
  void initState() {
    super.initState();
    _checkCachedSession();
  }

  /// Checks if there's a cached session available for offline access.
  void _checkCachedSession() {
    final authRepository = ref.read(authRepositoryProvider);
    final hasCached = authRepository.hasCachedSession;
    final email = authRepository.currentFirebaseUser?.email;

    setState(() {
      _hasCachedSession = hasCached;
      _cachedUserEmail = email;
      if (email != null) {
        _emailController.text = email;
      }
    });
  }

  /// Continues with cached session (offline mode).
  Future<void> _handleContinueOffline() async {
    setState(() => _isLoading = true);

    try {
      final authRepository = ref.read(authRepositoryProvider);
      final cachedUser = await authRepository.tryRestoreCachedSession();

      if (cachedUser != null) {
        // Router will redirect based on auth state
        // Just show success message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.cloud_off, color: Colors.white),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Welcome back, ${cachedUser.displayName}! Working offline.',
                    ),
                  ),
                ],
              ),
              backgroundColor: Colors.blue.shade700,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } else {
        if (mounted) {
          _showErrorSnackBar(
            'Session expired. Please sign in with internet connection.',
            isNetworkError: true,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        _showErrorSnackBar(
          'Failed to restore session. Please try signing in.',
          isNetworkError: false,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Validates email format.
  String? _validateEmail(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your email';
    }
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(value)) {
      return 'Please enter a valid email';
    }
    return null;
  }

  /// Validates password.
  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your password';
    }
    if (value.length < AppConstants.minPasswordLength) {
      return 'Password must be at least ${AppConstants.minPasswordLength} characters';
    }
    return null;
  }

  /// Handles the sign-in process.
  Future<void> _handleSignIn() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final authRepository = ref.read(authRepositoryProvider);
      await authRepository.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
      // Navigation is handled by GoRouter based on auth state
    } on AuthException catch (e) {
      if (mounted) {
        _showErrorFeedback(e);
      }
    } catch (e) {
      if (mounted) {
        _showErrorSnackBar(
          AppConstants.genericErrorMessage,
          isNetworkError: false,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  /// Shows appropriate error feedback based on error type.
  void _showErrorFeedback(AuthException e) {
    IconData icon;
    Color bgColor;

    switch (e.type) {
      case AuthErrorType.networkError:
        icon = Icons.wifi_off;
        bgColor = Colors.orange.shade700;
        break;
      case AuthErrorType.invalidCredentials:
        icon = Icons.lock_outline;
        bgColor = AppTheme.errorColor;
        break;
      case AuthErrorType.userNotFound:
        icon = Icons.person_off;
        bgColor = AppTheme.errorColor;
        break;
      case AuthErrorType.tooManyRequests:
        icon = Icons.timer_off;
        bgColor = Colors.orange.shade700;
        break;
      case AuthErrorType.userDisabled:
        icon = Icons.block;
        bgColor = Colors.red.shade800;
        break;
      default:
        icon = Icons.error_outline;
        bgColor = AppTheme.errorColor;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(e.message)),
          ],
        ),
        backgroundColor: bgColor,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  /// Shows an error SnackBar.
  void _showErrorSnackBar(String message, {bool isNetworkError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isNetworkError ? Icons.wifi_off : Icons.error_outline,
              color: Colors.white,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: isNetworkError
            ? Colors.orange.shade700
            : AppTheme.errorColor,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.width > 600;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isTablet ? size.width * 0.2 : AppTheme.spacingLarge,
              vertical: AppTheme.spacingLarge,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Logo / App Name
                _buildHeader(),

                SizedBox(height: isTablet ? 60 : 48),

                // Login Form
                _buildLoginForm(),

                const SizedBox(height: AppTheme.spacingLarge),

                // Sign In Button
                _buildSignInButton(),

                // Continue Offline Button (only shown if cached session exists)
                if (_hasCachedSession) ...[
                  const SizedBox(height: AppTheme.spacingSmall),
                  _buildContinueOfflineButton(),
                ],

                const SizedBox(height: AppTheme.spacingMedium),

                // Register Link
                _buildRegisterLink(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Builds the header section with app logo and title.
  Widget _buildHeader() {
    return Column(
      children: [
        // App Logo
        ClipRRect(
          borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
          child: Image.asset(
            'assets/YMMLogo.png',
            width: 200,
            height: 200,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(height: AppTheme.spacingLarge),
        Text(
          'Welcome Back',
          style: Theme.of(context).textTheme.displaySmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppTheme.spacingSmall),
        Text(
          'Sign in to continue',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: AppTheme.textSecondary),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  /// Builds the login form with email and password fields.
  Widget _buildLoginForm() {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          // Email field
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            enabled: !_isLoading,
            decoration: const InputDecoration(
              labelText: 'Email',
              hintText: 'Enter your email',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: _validateEmail,
          ),
          const SizedBox(height: AppTheme.spacingMedium),

          // Password field
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            enabled: !_isLoading,
            decoration: InputDecoration(
              labelText: 'Password',
              hintText: 'Enter your password',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: () {
                  setState(() => _obscurePassword = !_obscurePassword);
                },
              ),
            ),
            validator: _validatePassword,
            onFieldSubmitted: (_) => _handleSignIn(),
          ),
        ],
      ),
    );
  }

  /// Builds the sign-in button.
  Widget _buildSignInButton() {
    return SizedBox(
      height: 56,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _handleSignIn,
        child: _isLoading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : const Text('Sign In'),
      ),
    );
  }

  /// Builds the continue offline button for cached sessions.
  Widget _buildContinueOfflineButton() {
    return SizedBox(
      height: 56,
      child: OutlinedButton.icon(
        onPressed: _isLoading ? null : _handleContinueOffline,
        icon: const Icon(Icons.cloud_off),
        label: Text(
          _cachedUserEmail != null
              ? 'Continue as ${_cachedUserEmail!.split('@').first}'
              : 'Continue Offline',
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.blue.shade700,
          side: BorderSide(color: Colors.blue.shade700),
        ),
      ),
    );
  }

  /// Builds the register link.
  Widget _buildRegisterLink() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          "Don't have an account?",
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: AppTheme.textSecondary),
        ),
        TextButton(
          onPressed: _isLoading
              ? null
              : () => context.go(AppConstants.registerPath),
          child: const Text('Register'),
        ),
      ],
    );
  }
}
