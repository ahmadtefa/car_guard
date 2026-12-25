import 'package:car_guard/core/services/storage_service.dart';
import 'package:car_guard/features/permissions/models/permission_step.dart';
import 'package:car_guard/features/permissions/providers/permission_setup_provider.dart';
import 'package:car_guard/features/permissions/services/permission_setup_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// In-memory platform double: answers come from a map the test controls.
class FakePermissionSetupService implements PermissionSetupService {
  FakePermissionSetupService({
    this.sdkLevel = 34,
    Map<PermissionStep, PermissionGrantState>? states,
    this.grantOnRequest = const {},
    this.settingsOpened = 0,
  }) : states = states ??
            {
              PermissionStep.location: PermissionGrantState.denied,
              PermissionStep.notifications: PermissionGrantState.denied,
              PermissionStep.batteryExemption: PermissionGrantState.denied,
            };

  int sdkLevel;
  final Map<PermissionStep, PermissionGrantState> states;

  /// What a dialog returns when it is shown for a step.
  final Map<PermissionStep, PermissionGrantState> grantOnRequest;

  int settingsOpened;
  int requestCount = 0;

  /// Set to make the next request throw, like a missing plugin would.
  bool failRequests = false;

  @override
  Future<int> androidSdkLevel() async => sdkLevel;

  @override
  Future<PermissionGrantState> check(PermissionStep step) async {
    if (!PermissionSetupState.isApplicable(step, sdkLevel)) {
      return PermissionGrantState.notApplicable;
    }
    return states[step] ?? PermissionGrantState.denied;
  }

  @override
  Future<PermissionGrantState> request(PermissionStep step) async {
    requestCount++;
    if (failRequests) throw StateError('no plugin');
    final result = grantOnRequest[step] ?? states[step] ??
        PermissionGrantState.denied;
    states[step] = result;
    return result;
  }

  @override
  Future<bool> openSystemSettings() async {
    settingsOpened++;
    return true;
  }
}

/// Minimal in-memory StorageService.
class FakeStorageService implements StorageService {
  final Map<String, String> values = {};

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<void> clear() async => values.clear();
}

ProviderContainer _container(
  FakePermissionSetupService service, {
  FakeStorageService? storage,
}) {
  final container = ProviderContainer(
    overrides: [
      permissionSetupServiceProvider.overrideWithValue(service),
      if (storage != null) storageServiceProvider.overrideWithValue(storage),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('permissionSetupProvider', () {
    test('reads every step and reports what is missing', () async {
      final service = FakePermissionSetupService(
        states: {
          PermissionStep.location: PermissionGrantState.granted,
          PermissionStep.notifications: PermissionGrantState.denied,
          PermissionStep.batteryExemption: PermissionGrantState.denied,
        },
      );

      final state = await _container(service).read(permissionSetupProvider.future);

      expect(state.sdkLevel, 34);
      expect(
        state.requirementFor(PermissionStep.location).state,
        PermissionGrantState.granted,
      );
      expect(state.allSatisfied, isFalse);
      expect(state.satisfiedCount, 1);
      expect(state.applicableCount, 3);
      expect(state.nextPending, PermissionStep.notifications);
    });

    test('notifications are not applicable below Android 13', () async {
      final service = FakePermissionSetupService(
        sdkLevel: 30,
        states: {
          PermissionStep.location: PermissionGrantState.granted,
          PermissionStep.batteryExemption: PermissionGrantState.granted,
        },
      );

      final state = await _container(service).read(permissionSetupProvider.future);

      expect(
        state.requirementFor(PermissionStep.notifications).state,
        PermissionGrantState.notApplicable,
      );
      expect(state.applicableCount, 2);
      expect(state.allSatisfied, isTrue);
    });

    test('request stores the granted answer and moves the next step on',
        () async {
      final service = FakePermissionSetupService(
        grantOnRequest: {PermissionStep.location: PermissionGrantState.granted},
      );
      final container = _container(service);

      await container.read(permissionSetupProvider.future);
      expect(
        container.read(permissionSetupProvider).value!.nextPending,
        PermissionStep.location,
      );

      final result = await container
          .read(permissionSetupProvider.notifier)
          .request(PermissionStep.location);

      expect(result, PermissionGrantState.granted);
      final state = container.read(permissionSetupProvider).value!;
      expect(
        state.requirementFor(PermissionStep.location).state,
        PermissionGrantState.granted,
      );
      expect(state.nextPending, PermissionStep.notifications);
      expect(state.satisfiedCount, 1);
    });

    test('request keeps a denied answer and asks again next time', () async {
      final service = FakePermissionSetupService(
        grantOnRequest: {PermissionStep.location: PermissionGrantState.denied},
      );
      final container = _container(service);

      await container.read(permissionSetupProvider.future);
      final result = await container
          .read(permissionSetupProvider.notifier)
          .request(PermissionStep.location);

      expect(result, PermissionGrantState.denied);
      final state = container.read(permissionSetupProvider).value!;
      expect(
        state.requirementFor(PermissionStep.location).state,
        PermissionGrantState.denied,
      );
      expect(
        state.requirementFor(PermissionStep.location).needsSystemSettings,
        isFalse,
      );
      expect(state.nextPending, PermissionStep.location);
    });

    test('a permanently denied answer points at the settings page', () async {
      final service = FakePermissionSetupService(
        grantOnRequest: {
          PermissionStep.batteryExemption:
              PermissionGrantState.permanentlyDenied,
        },
      );
      final container = _container(service);

      await container.read(permissionSetupProvider.future);
      await container
          .read(permissionSetupProvider.notifier)
          .request(PermissionStep.batteryExemption);

      final requirement = container
          .read(permissionSetupProvider)
          .value!
          .requirementFor(PermissionStep.batteryExemption);
      expect(requirement.state, PermissionGrantState.permanentlyDenied);
      expect(requirement.needsSystemSettings, isTrue);
    });

    test('a failing platform call is reported as denied, never thrown',
        () async {
      final service = FakePermissionSetupService()..failRequests = true;
      final container = _container(service);

      await container.read(permissionSetupProvider.future);
      final result = await container
          .read(permissionSetupProvider.notifier)
          .request(PermissionStep.location);

      expect(result, PermissionGrantState.denied);
      expect(
        container.read(permissionSetupProvider).value!
            .requirementFor(PermissionStep.location)
            .state,
        PermissionGrantState.denied,
      );
    });

    test('recheck picks up a permission changed outside the app', () async {
      final service = FakePermissionSetupService();
      final container = _container(service);

      await container.read(permissionSetupProvider.future);
      expect(
        container
            .read(permissionSetupProvider)
            .value!
            .requirementFor(PermissionStep.location)
            .state,
        PermissionGrantState.denied,
      );

      service.states[PermissionStep.location] = PermissionGrantState.granted;
      await container
          .read(permissionSetupProvider.notifier)
          .recheck(PermissionStep.location);

      expect(
        container
            .read(permissionSetupProvider)
            .value!
            .requirementFor(PermissionStep.location)
            .state,
        PermissionGrantState.granted,
      );
    });

    test('refresh re-reads every step from the platform', () async {
      final service = FakePermissionSetupService();
      final container = _container(service);

      await container.read(permissionSetupProvider.future);
      expect(container.read(permissionSetupProvider).value!.allSatisfied,
          isFalse);

      service.states
        ..[PermissionStep.location] = PermissionGrantState.granted
        ..[PermissionStep.notifications] = PermissionGrantState.granted
        ..[PermissionStep.batteryExemption] = PermissionGrantState.granted;

      await container.read(permissionSetupProvider.notifier).refresh();

      expect(container.read(permissionSetupProvider).value!.allSatisfied,
          isTrue);
    });

    test('opening the system settings re-reads the answers afterwards',
        () async {
      final service = FakePermissionSetupService();
      final container = _container(service);

      await container.read(permissionSetupProvider.future);
      service.states[PermissionStep.notifications] =
          PermissionGrantState.granted;

      await container.read(permissionSetupProvider.notifier).openSystemSettings();

      expect(service.settingsOpened, 1);
      expect(
        container
            .read(permissionSetupProvider)
            .value!
            .requirementFor(PermissionStep.notifications)
            .state,
        PermissionGrantState.granted,
      );
    });
  });

  group('permissionsIntroProvider', () {
    test('the screen shows on first run and stays away after being seen',
        () async {
      final storage = FakeStorageService();
      final container = _container(
        FakePermissionSetupService(),
        storage: storage,
      );

      expect(await container.read(permissionsIntroProvider.future), isFalse);

      await container.read(permissionsIntroProvider.notifier).markSeen();

      expect(container.read(permissionsIntroProvider).value, isTrue);
      expect(storage.values[permissionsIntroSeenStorageKey], 'true');
    });

    test('a stored flag keeps the screen away on later launches', () async {
      final storage = FakeStorageService()
        ..values[permissionsIntroSeenStorageKey] = 'true';
      final container = _container(
        FakePermissionSetupService(),
        storage: storage,
      );

      expect(await container.read(permissionsIntroProvider.future), isTrue);
    });

    test('an unreadable storage never blocks the app', () async {
      final container = ProviderContainer(
        overrides: [
          permissionSetupServiceProvider
              .overrideWithValue(FakePermissionSetupService()),
          storageServiceProvider.overrideWithValue(_BrokenStorageService()),
        ],
      );
      addTearDown(container.dispose);

      expect(await container.read(permissionsIntroProvider.future), isFalse);
    });
  });
}

class _BrokenStorageService implements StorageService {
  @override
  Future<void> write(String key, String value) async =>
      throw StateError('read-only');

  @override
  Future<String?> read(String key) async => throw StateError('read-only');

  @override
  Future<void> delete(String key) async => throw StateError('read-only');

  @override
  Future<void> clear() async => throw StateError('read-only');
}
