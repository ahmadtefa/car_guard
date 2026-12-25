import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/widgets/secondary_button.dart';
import '../../../core/widgets/section_title.dart';
import '../providers/permission_setup_provider.dart';

/// Settings entry that reopens the permissions screen and shows, at a
/// glance, how many of the needed permissions are in place.
class PermissionsSection extends ConsumerWidget {
  const PermissionsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(l10nProvider);
    final setup = ref.watch(permissionSetupProvider).value;

    final summary = setup == null
        ? l.permissionReviewInfo
        : l.permissionSummary(setup.satisfiedCount, setup.applicableCount);
    final needsAttention = setup != null && !setup.allSatisfied;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(title: l.permissionReviewTitle, subtitle: l.permissionReviewInfo),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Text(
            summary,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: needsAttention ? AppColors.warning : null,
                ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SecondaryButton(
          onPressed: () => context.push('/permissions'),
          child: Text(l.permissionReviewTitle),
        ),
      ],
    );
  }
}
