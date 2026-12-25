import 'package:car_guard/features/permissions/models/permission_step.dart';
import 'package:flutter_test/flutter_test.dart';

PermissionSetupState _state(
  Map<PermissionStep, PermissionGrantState> states, {
  int sdkLevel = 34,
}) {
  return PermissionSetupState(
    sdkLevel: sdkLevel,
    requirements: [
      for (final step in PermissionStep.values)
        PermissionRequirement(step: step, state: states[step]!),
    ],
  );
}

void main() {
  group('applicability by Android version', () {
    test('notifications only exist from Android 13 (API 33)', () {
      expect(
        PermissionSetupState.isApplicable(PermissionStep.notifications, 32),
        isFalse,
      );
      expect(
        PermissionSetupState.isApplicable(PermissionStep.notifications, 33),
        isTrue,
      );
      expect(
        PermissionSetupState.isApplicable(PermissionStep.notifications, 35),
        isTrue,
      );
    });

    test('location and the battery exemption exist from Android 6 (API 23)',
        () {
      expect(
        PermissionSetupState.isApplicable(PermissionStep.location, 22),
        isFalse,
      );
      expect(
        PermissionSetupState.isApplicable(PermissionStep.location, 23),
        isTrue,
      );
      expect(
        PermissionSetupState.isApplicable(PermissionStep.batteryExemption, 22),
        isFalse,
      );
      expect(
        PermissionSetupState.isApplicable(PermissionStep.batteryExemption, 23),
        isTrue,
      );
    });

    test('a non-Android platform (sdk 0) needs nothing', () {
      final state = _state(
        {
          PermissionStep.location: PermissionGrantState.notApplicable,
          PermissionStep.notifications: PermissionGrantState.notApplicable,
          PermissionStep.batteryExemption: PermissionGrantState.notApplicable,
        },
        sdkLevel: 0,
      );

      expect(state.applicableCount, 0);
      expect(state.allSatisfied, isTrue);
      expect(state.nextPending, isNull);
    });
  });

  group('what counts as done', () {
    test('a granted step is satisfied and asks for nothing', () {
      const requirement = PermissionRequirement(
        step: PermissionStep.location,
        state: PermissionGrantState.granted,
      );

      expect(requirement.isApplicable, isTrue);
      expect(requirement.isSatisfied, isTrue);
      expect(requirement.needsSystemSettings, isFalse);
    });

    test('a denied step is still pending', () {
      const requirement = PermissionRequirement(
        step: PermissionStep.location,
        state: PermissionGrantState.denied,
      );

      expect(requirement.isSatisfied, isFalse);
      expect(requirement.needsSystemSettings, isFalse);
    });

    test('a permanently denied step is pending and needs the settings page',
        () {
      const requirement = PermissionRequirement(
        step: PermissionStep.notifications,
        state: PermissionGrantState.permanentlyDenied,
      );

      expect(requirement.isSatisfied, isFalse);
      expect(requirement.needsSystemSettings, isTrue);
    });

    test('a not-applicable step counts as done but is not applicable', () {
      const requirement = PermissionRequirement(
        step: PermissionStep.notifications,
        state: PermissionGrantState.notApplicable,
      );

      expect(requirement.isApplicable, isFalse);
      expect(requirement.isSatisfied, isTrue);
    });
  });

  group('summary and ordering', () {
    test('nextPending walks location, notifications, battery in order', () {
      final state = _state({
        PermissionStep.location: PermissionGrantState.denied,
        PermissionStep.notifications: PermissionGrantState.denied,
        PermissionStep.batteryExemption: PermissionGrantState.denied,
      });

      expect(state.nextPending, PermissionStep.location);

      final afterLocation = state.withRequirement(
        const PermissionRequirement(
          step: PermissionStep.location,
          state: PermissionGrantState.granted,
        ),
      );
      expect(afterLocation.nextPending, PermissionStep.notifications);

      final afterNotifications = afterLocation.withRequirement(
        const PermissionRequirement(
          step: PermissionStep.notifications,
          state: PermissionGrantState.granted,
        ),
      );
      expect(afterNotifications.nextPending, PermissionStep.batteryExemption);

      final allDone = afterNotifications.withRequirement(
        const PermissionRequirement(
          step: PermissionStep.batteryExemption,
          state: PermissionGrantState.granted,
        ),
      );
      expect(allDone.nextPending, isNull);
      expect(allDone.allSatisfied, isTrue);
    });

    test('a not-applicable step is skipped when picking the next one', () {
      final state = _state(
        {
          PermissionStep.location: PermissionGrantState.granted,
          PermissionStep.notifications: PermissionGrantState.notApplicable,
          PermissionStep.batteryExemption: PermissionGrantState.denied,
        },
        sdkLevel: 30,
      );

      expect(state.nextPending, PermissionStep.batteryExemption);
      expect(state.satisfiedCount, 2);
      expect(state.applicableCount, 2);
    });

    test('withRequirement replaces in place and keeps the display order', () {
      final state = _state({
        PermissionStep.location: PermissionGrantState.denied,
        PermissionStep.notifications: PermissionGrantState.denied,
        PermissionStep.batteryExemption: PermissionGrantState.denied,
      });

      final updated = state.withRequirement(
        const PermissionRequirement(
          step: PermissionStep.batteryExemption,
          state: PermissionGrantState.granted,
        ),
      );

      expect(
        updated.requirements.map((r) => r.step).toList(),
        PermissionStep.values,
      );
      expect(
        updated.requirementFor(PermissionStep.batteryExemption).state,
        PermissionGrantState.granted,
      );
      expect(
        updated.requirementFor(PermissionStep.location).state,
        PermissionGrantState.denied,
      );
    });

    test('a missing entry reads as not applicable instead of throwing', () {
      const state = PermissionSetupState(requirements: [], sdkLevel: 34);

      expect(
        state.requirementFor(PermissionStep.location).state,
        PermissionGrantState.notApplicable,
      );
      expect(state.allSatisfied, isTrue);
    });
  });
}
