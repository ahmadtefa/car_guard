import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/storage_service.dart';
import '../models/permission_step.dart';
import '../services/permission_setup_service.dart';

/// Storage key for the "the first-run permissions screen was already shown"
/// flag. Kept out of AppSettings on purpose: the settings backup/restore flow
/// must not resurrect or drop the onboarding state.
const String permissionsIntroSeenStorageKey = 'permissions_intro_seen';

final permissionSetupServiceProvider = Provider<PermissionSetupService>(
  (ref) => const PermissionHandlerSetupService(),
);

/// Current answer for each permission, read from Android.
final permissionSetupProvider =
    AsyncNotifierProvider<PermissionSetupNotifier, PermissionSetupState>(
      PermissionSetupNotifier.new,
    );

class PermissionSetupNotifier extends AsyncNotifier<PermissionSetupState> {
  @override
  Future<PermissionSetupState> build() => _load();

  Future<PermissionSetupState> _load() async {
    final service = ref.read(permissionSetupServiceProvider);
    final sdkLevel = await service.androidSdkLevel();

    final requirements = <PermissionRequirement>[];
    for (final step in PermissionStep.values) {
      requirements.add(
        PermissionRequirement(
          step: step,
          state: PermissionSetupState.isApplicable(step, sdkLevel)
              ? await service.check(step)
              : PermissionGrantState.notApplicable,
        ),
      );
    }

    return PermissionSetupState(
      requirements: requirements,
      sdkLevel: sdkLevel,
    );
  }

  /// Re-reads every step (used when the screen opens or the app resumes).
  Future<void> refresh() async {
    state = const AsyncValue<PermissionSetupState>.loading();
    state = await AsyncValue.guard(_load);
  }

  /// Asks Android for [step] and stores what came back.
  Future<PermissionGrantState> request(PermissionStep step) async {
    final service = ref.read(permissionSetupServiceProvider);

    PermissionGrantState result;
    try {
      result = await service.request(step);
    } catch (_) {
      result = PermissionGrantState.denied;
    }

    final current = state.value;
    if (current != null) {
      state = AsyncValue.data(
        current.withRequirement(
          PermissionRequirement(step: step, state: result),
        ),
      );
    }

    return result;
  }

  /// Re-reads a single step, e.g. after the user came back from the system
  /// settings page.
  Future<void> recheck(PermissionStep step) async {
    final current = state.value;
    if (current == null) return;

    final service = ref.read(permissionSetupServiceProvider);
    PermissionGrantState result;
    try {
      result = await service.check(step);
    } catch (_) {
      result = PermissionGrantState.denied;
    }

    state = AsyncValue.data(
      current.withRequirement(
        PermissionRequirement(step: step, state: result),
      ),
    );
  }

  /// Opens the app settings page and re-reads every step when the user
  /// returns, so a permission changed by hand shows up immediately.
  Future<void> openSystemSettings() async {
    final service = ref.read(permissionSetupServiceProvider);
    await service.openSystemSettings();
    await refresh();
  }
}

/// Whether the one-time first-run permissions screen was already shown.
final permissionsIntroProvider =
    AsyncNotifierProvider<PermissionsIntroNotifier, bool>(
      PermissionsIntroNotifier.new,
    );

class PermissionsIntroNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    try {
      final raw = await ref
          .read(storageServiceProvider)
          .read(permissionsIntroSeenStorageKey);
      return raw == 'true';
    } catch (_) {
      // Never block the app on a storage read; the screen stays skippable.
      return false;
    }
  }

  /// Remembers that the screen was shown, so it does not come back by itself.
  Future<void> markSeen() async {
    state = const AsyncValue<bool>.data(true);
    try {
      await ref
          .read(storageServiceProvider)
          .write(permissionsIntroSeenStorageKey, 'true');
    } catch (_) {
      // Best effort: worst case the screen appears once more next launch.
    }
  }
}
