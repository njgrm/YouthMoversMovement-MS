import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Enum representing the current connectivity status.
enum ConnectivityStatus {
  online,
  offline,
  syncing,
}

/// Service to monitor network connectivity and Firestore sync status.
class ConnectivityService {
  final FirebaseFirestore _firestore;
  Timer? _checkTimer;
  final _statusController = StreamController<ConnectivityStatus>.broadcast();
  ConnectivityStatus _currentStatus = ConnectivityStatus.online;

  ConnectivityService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance {
    _startPeriodicCheck();
    _listenToFirestoreStatus();
  }

  /// Stream of connectivity status changes.
  Stream<ConnectivityStatus> get statusStream => _statusController.stream;

  /// Current connectivity status.
  ConnectivityStatus get currentStatus => _currentStatus;

  /// Check if currently online.
  bool get isOnline => _currentStatus == ConnectivityStatus.online;

  /// Start periodic connectivity check.
  void _startPeriodicCheck() {
    _checkTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _checkConnectivity();
    });
    // Initial check
    _checkConnectivity();
  }

  /// Listen to Firestore's network status.
  void _listenToFirestoreStatus() {
    _firestore.snapshotsInSync().listen((_) {
      // When snapshots sync, we're online and synced
      if (_currentStatus != ConnectivityStatus.online) {
        _updateStatus(ConnectivityStatus.online);
      }
    });
  }

  /// Check connectivity by attempting to reach the internet.
  Future<void> _checkConnectivity() async {
    try {
      final result = await InternetAddress.lookup('google.com')
          .timeout(const Duration(seconds: 5));
      if (result.isNotEmpty && result[0].rawAddress.isNotEmpty) {
        _updateStatus(ConnectivityStatus.online);
      } else {
        _updateStatus(ConnectivityStatus.offline);
      }
    } on SocketException catch (_) {
      _updateStatus(ConnectivityStatus.offline);
    } on TimeoutException catch (_) {
      _updateStatus(ConnectivityStatus.offline);
    } catch (_) {
      // Keep current status if check fails unexpectedly
    }
  }

  /// Update status and notify listeners.
  void _updateStatus(ConnectivityStatus newStatus) {
    if (_currentStatus != newStatus) {
      _currentStatus = newStatus;
      _statusController.add(newStatus);
    }
  }

  /// Manually trigger a connectivity check.
  Future<bool> checkNow() async {
    await _checkConnectivity();
    return isOnline;
  }

  /// Dispose resources.
  void dispose() {
    _checkTimer?.cancel();
    _statusController.close();
  }
}

/// Provider for the connectivity service.
final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  final service = ConnectivityService();
  ref.onDispose(() => service.dispose());
  return service;
});

/// Provider for the current connectivity status stream.
final connectivityStatusProvider = StreamProvider<ConnectivityStatus>((ref) {
  final service = ref.watch(connectivityServiceProvider);
  return service.statusStream;
});

/// Provider for checking if currently online.
final isOnlineProvider = Provider<bool>((ref) {
  final statusAsync = ref.watch(connectivityStatusProvider);
  return statusAsync.maybeWhen(
    data: (status) => status == ConnectivityStatus.online,
    orElse: () => true, // Assume online by default
  );
});
