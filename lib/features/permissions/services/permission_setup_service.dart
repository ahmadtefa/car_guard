import 'package:permission_handler/permission_handler.dart';

import '../../../core/services/network_binding_service.dart';
import '../models/permission_step.dart';

/// Platform bridge behind the permissions setup screen.
///
/// Kept as an interface so the screen and its notifier can be tested without
/// a real device: the tests inject a fake instead of touching Android.
abstract class PermissionSetupService {
  /// Android API level, or 0 when the platform is not Android.
  Future<int> androidSdkLevel();

  /// Reads the current answer for [step] without showing any dialog.
  Future<PermissionGrantState> check(PermissionStep step);

  /// Shows the system dialog for [step] and returns the new answer.
  Future<PermissionGrantState> request(PermissionStep step);

  /// Opens the app's system settings page, where a permanently denied
  /// permission (or the battery setting) can be changed by hand.
  Future<bool> openSystemSettings();
}

/// Real implementation: permission_handler for the dialogs plus the existing
/// network channel for the SDK level.
class PermissionHandlerSetupService implements PermissionSetupService {
  const PermissionHandlerSetupService();

  @override
  Future<int> androidSdkLevel() => NetworkBindingService.androidSdkLevel();

  @override
  Future<PermissionGrantState> check(PermissionStep step) async {
    final sdk = await androidSdkLevel();
    if (!PermissionSetupState.isApplicable(step, sdk)) {
      return PermissionGrantState.notApplicable;
    }

    try {
      return _map(await _permissionFor(step).status);
    } catch (_) {
      // A missing plugin (desktop, tests) must not crash the screen.
      return PermissionGrantState.denied;
    }
  }

  @override
  Future<PermissionGrantState> request(PermissionStep step) async {
    final current = await check(step);
    if (current == PermissionGrantState.granted ||
        current == PermissionGrantState.notApplicable) {
      return current;
    }

    try {
      // For the battery step this opens the system
      // "ignore battery optimisations" dialog; for the others it is the
      // normal runtime permission prompt.
      return _map(await _permissionFor(step).request());
    } catch (_) {
      return PermissionGrantState.denied;
    }
  }

  @override
  Future<bool> openSystemSettings() async {
    try {
      return await openAppSettings();
    } catch (_) {
      return false;
    }
  }

  Permission _permissionFor(PermissionStep step) {
    return switch (step) {
      // Fine location drives GPS speed and trip distance.
      PermissionStep.location => Permission.locationWhenInUse,
      PermissionStep.notifications => Permission.notification,
      PermissionStep.batteryExemption => Permission.ignoreBatteryOptimizations,
    };
  }

  PermissionGrantState _map(PermissionStatus status) {
    if (status.isGranted || status.isLimited || status.isProvisional) {
      return PermissionGrantState.granted;
    }
    if (status.isPermanentlyDenied || status.isRestricted) {
      return PermissionGrantState.permanentlyDenied;
    }
    return PermissionGrantState.denied;
  }
}
