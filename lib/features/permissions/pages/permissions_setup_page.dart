import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_radius.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/secondary_button.dart';
import '../models/permission_step.dart';
import '../providers/permission_setup_provider.dart';

/// Explains the three permissions the app needs and lets the user grant them.
///
/// Two entry points:
/// * first run ([firstRun] true) — shown once before the dashboard, with a
///   skip that lets the user in anyway;
/// * settings — pushed as a normal route so a denied permission can be fixed
///   later without reinstalling.
class PermissionsSetupPage extends ConsumerStatefulWidget {
  const PermissionsSetupPage({super.key, this.firstRun = false});

  /// True for the one-time first-run screen.
  final bool firstRun;

  @override
  ConsumerState<PermissionsSetupPage> createState() =>
      _PermissionsSetupPageState();
}

class _PermissionsSetupPageState extends ConsumerState<PermissionsSetupPage>
    with WidgetsBindingObserver {
  /// The step whose dialog is open right now; its button shows a spinner.
  PermissionStep? _busyStep;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Re-read the answers when the screen opens: the user may have changed
    // them from the system settings since the app started.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(permissionSetupProvider.notifier).refresh();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from the system settings page: show what changed.
    if (state == AppLifecycleState.resumed) {
      ref.read(permissionSetupProvider.notifier).refresh();
    }
  }

  Future<void> _ask(PermissionStep step) async {
    setState(() => _busyStep = step);

    final result = await ref
        .read(permissionSetupProvider.notifier)
        .request(step);

    if (!mounted) return;
    setState(() => _busyStep = null);

    if (result == PermissionGrantState.denied ||
        result == PermissionGrantState.permanentlyDenied) {
      final l = ref.read(l10nProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.permissionBlockedHint)),
      );
    }
  }

  Future<void> _openSystemSettings() async {
    await ref.read(permissionSetupProvider.notifier).openSystemSettings();
  }

  /// Leaves the screen. On first run the flag is stored so the screen does
  /// not come back on the next launch.
  Future<void> _leave() async {
    if (widget.firstRun) {
      await ref.read(permissionsIntroProvider.notifier).markSeen();
      return;
    }

    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final l = ref.watch(l10nProvider);
    final setup = ref.watch(permissionSetupProvider);
    final state = setup.value;

    return Scaffold(
      appBar: AppBar(
        title: Text(l.permissionsTitle),
        automaticallyImplyLeading: !widget.firstRun,
      ),
      body: SafeArea(
        child: state == null
            ? Center(
                child: setup.hasError
                    ? Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Text(
                          l.permissionLoadFailed,
                          textAlign: TextAlign.center,
                        ),
                      )
                    : const CircularProgressIndicator(),
              )
            : ListView(
                padding: AppSpacing.padding,
                children: [
                  if (widget.firstRun) ...[
                    Text(
                      l.permissionsIntroLead,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      l.permissionsIntroBody,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  for (final step in PermissionStep.values) ...[
                    _PermissionCard(
                      title: _title(step, l),
                      why: _why(step, l),
                      icon: _icon(step),
                      requirement: state.requirementFor(step),
                      busy: _busyStep == step,
                      stateLabel: _stateLabel(
                        state.requirementFor(step).state,
                        l,
                      ),
                      actionLabel: _actionLabel(
                        state.requirementFor(step).state,
                        l,
                      ),
                      onAsk: () => _ask(step),
                      onOpenSettings: _openSystemSettings,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  if (widget.firstRun) ...[
                    PrimaryButton(
                      onPressed: _leave,
                      child: Text(
                        state.allSatisfied
                            ? l.permissionFinish
                            : l.permissionContinue,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextButton(
                      onPressed: _leave,
                      child: Text(l.permissionSkipForNow),
                    ),
                  ] else
                    SecondaryButton(
                      onPressed: _leave,
                      child: Text(l.permissionClose),
                    ),
                ],
              ),
      ),
    );
  }

  String _title(PermissionStep step, AppL10n l) {
    return switch (step) {
      PermissionStep.location => l.permissionLocationTitle,
      PermissionStep.notifications => l.permissionNotificationsTitle,
      PermissionStep.batteryExemption => l.permissionBatteryTitle,
    };
  }

  String _why(PermissionStep step, AppL10n l) {
    return switch (step) {
      PermissionStep.location => l.permissionLocationWhy,
      PermissionStep.notifications => l.permissionNotificationsWhy,
      PermissionStep.batteryExemption => l.permissionBatteryWhy,
    };
  }

  IconData _icon(PermissionStep step) {
    return switch (step) {
      PermissionStep.location => Icons.gps_fixed_rounded,
      PermissionStep.notifications => Icons.notifications_active_rounded,
      PermissionStep.batteryExemption => Icons.battery_alert_rounded,
    };
  }

  String _stateLabel(PermissionGrantState state, AppL10n l) {
    return switch (state) {
      PermissionGrantState.granted => l.permissionGranted,
      PermissionGrantState.denied => l.permissionDenied,
      PermissionGrantState.permanentlyDenied => l.permissionPermanentlyDenied,
      PermissionGrantState.notApplicable => l.permissionNotApplicable,
    };
  }

  /// Null hides the action button: granted and not-applicable steps need
  /// nothing from the user.
  String? _actionLabel(PermissionGrantState state, AppL10n l) {
    return switch (state) {
      PermissionGrantState.granted => null,
      PermissionGrantState.notApplicable => null,
      PermissionGrantState.denied => l.permissionGrant,
      PermissionGrantState.permanentlyDenied => l.permissionOpenSettings,
    };
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.title,
    required this.why,
    required this.icon,
    required this.requirement,
    required this.stateLabel,
    required this.actionLabel,
    required this.busy,
    required this.onAsk,
    required this.onOpenSettings,
  });

  final String title;
  final String why;
  final IconData icon;
  final PermissionRequirement requirement;
  final String stateLabel;
  final String? actionLabel;
  final bool busy;
  final VoidCallback onAsk;
  final VoidCallback onOpenSettings;

  Color get _stateColor {
    if (requirement.isSatisfied) return AppColors.success;
    if (requirement.state == PermissionGrantState.notApplicable) {
      return AppColors.textSecondary;
    }
    return AppColors.warning;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final action = actionLabel;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        borderRadius: AppRadius.medium,
        border: Border.all(
          color: theme.dividerColor.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: _stateColor, size: 22),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(title, style: theme.textTheme.titleSmall),
              ),
              const SizedBox(width: AppSpacing.sm),
              _StateChip(label: stateLabel, color: _stateColor),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(why, style: theme.textTheme.bodySmall),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: busy
                  ? const Padding(
                      padding: EdgeInsets.all(AppSpacing.sm),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : TextButton(
                      onPressed: requirement.needsSystemSettings
                          ? onOpenSettings
                          : onAsk,
                      child: Text(action),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StateChip extends StatelessWidget {
  const _StateChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadius.small,
      ),
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: color),
      ),
    );
  }
}
