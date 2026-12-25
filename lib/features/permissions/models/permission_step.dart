/// The Android permissions the app genuinely needs to work.
///
/// Order matters: the setup screen lists them in this order, and
/// [PermissionSetupState.nextPending] walks them the same way, so location
/// (the one the trip cards depend on) is asked for first.
enum PermissionStep { location, notifications, batteryExemption }

/// What Android currently says about one [PermissionStep].
enum PermissionGrantState {
  /// The user allowed it.
  granted,

  /// The user said no (or never answered); asking again is still possible.
  denied,

  /// Android will not show the request dialog again — only the system
  /// settings page can change it.
  permanentlyDenied,

  /// This Android version does not have the permission at all.
  notApplicable,
}

/// First Android API level that knows about each step.
///
/// * Location is a runtime permission since Android 6 (API 23), which is the
///   app's minSdk, so it is always applicable.
/// * POST_NOTIFICATIONS exists from Android 13 (API 33). Below that every
///   notification is delivered without asking.
/// * Battery-optimisation exemption (Doze) exists from Android 6 (API 23).
int minimumSdkFor(PermissionStep step) {
  return switch (step) {
    PermissionStep.location => 23,
    PermissionStep.notifications => 33,
    PermissionStep.batteryExemption => 23,
  };
}

/// One step plus the state Android reported for it.
class PermissionRequirement {
  const PermissionRequirement({required this.step, required this.state});

  final PermissionStep step;
  final PermissionGrantState state;

  /// Whether this step exists on the device's Android version.
  bool get isApplicable => state != PermissionGrantState.notApplicable;

  /// Whether nothing more is asked from the user for this step. A permission
  /// that does not exist on this Android version needs no action either.
  bool get isSatisfied =>
      state == PermissionGrantState.granted || !isApplicable;

  /// Whether only the system settings page can still change the answer.
  bool get needsSystemSettings =>
      state == PermissionGrantState.permanentlyDenied;
}

/// Everything the setup screen shows: one entry per [PermissionStep].
class PermissionSetupState {
  const PermissionSetupState({
    required this.requirements,
    required this.sdkLevel,
  });

  final List<PermissionRequirement> requirements;

  /// Android API level, or 0 when the platform is not Android.
  final int sdkLevel;

  /// Whether [step] exists on [sdkLevel].
  static bool isApplicable(PermissionStep step, int sdkLevel) =>
      sdkLevel >= minimumSdkFor(step);

  /// The entry for [step]; a missing entry counts as not applicable so the
  /// UI never has to guess.
  PermissionRequirement requirementFor(PermissionStep step) {
    for (final requirement in requirements) {
      if (requirement.step == step) return requirement;
    }
    return PermissionRequirement(
      step: step,
      state: PermissionGrantState.notApplicable,
    );
  }

  /// True when every step is granted or does not exist here.
  bool get allSatisfied => requirements.every((r) => r.isSatisfied);

  /// How many steps are done (granted or not applicable).
  int get satisfiedCount =>
      requirements.where((r) => r.isSatisfied).length;

  /// How many steps exist on this Android version.
  int get applicableCount =>
      requirements.where((r) => r.isApplicable).length;

  /// The first step still waiting for the user, in display order.
  PermissionStep? get nextPending {
    for (final step in PermissionStep.values) {
      final requirement = requirementFor(step);
      if (requirement.isApplicable && !requirement.isSatisfied) return step;
    }
    return null;
  }

  /// A copy with [updated] replacing its own step, keeping the order stable.
  PermissionSetupState withRequirement(PermissionRequirement updated) {
    final replaced = <PermissionRequirement>[
      for (final requirement in requirements)
        if (requirement.step == updated.step) updated else requirement,
    ];
    if (!replaced.any((r) => r.step == updated.step)) replaced.add(updated);
    return PermissionSetupState(
      requirements: replaced,
      sdkLevel: sdkLevel,
    );
  }
}
