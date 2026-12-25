import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/widgets/secondary_button.dart';
import '../providers/trip_provider.dart';

/// Two side-by-side cards fed by the phone GPS: current vehicle speed
/// (km/h) and the resettable trip distance (km).
class TripCards extends ConsumerWidget {
  const TripCards({super.key, this.showControls = true});

  /// Fullscreen keeps the two readings but omits the reset action and status
  /// copy so all four primary metrics fit on one screen.
  final bool showControls;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(tripProvider);
    final l = ref.watch(l10nProvider);

    final speedText =
        trip.hasFix ? trip.speedKmh.toStringAsFixed(0) : '--';
    final distanceText =
        trip.hasFix ? trip.distanceKm.toStringAsFixed(2) : '--';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _TripCard(
                title: l.vehicleSpeed,
                value: speedText,
                unit: l.kmh,
                icon: Icons.speed_rounded,
                color: AppColors.neonCyan,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _TripCard(
                title: l.tripDistance,
                value: distanceText,
                unit: l.km,
                icon: Icons.route_rounded,
                color: AppColors.neonGreen,
              ),
            ),
          ],
        ),

        if (showControls) ...[
          const SizedBox(height: AppSpacing.md),
          const TripResetControls(),
        ],
      ],
    );
  }
}

/// Reset-trip button plus the GPS status hint. Shared by every dashboard
/// style (classic gauges, Big Numbers, Rose, Lavender, Flamingo) so the reset
/// action never disappears when the style changes. Behaviour is unchanged:
/// disabled while the trip distance is zero, asks for confirmation first.
class TripResetControls extends ConsumerWidget {
  const TripResetControls({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(tripProvider);
    final l = ref.watch(l10nProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SecondaryButton(
          onPressed: trip.distanceKm > 0
              ? () => _confirmReset(context, ref, trip.distanceKm)
              : null,
          child: Text(l.resetTrip),
        ),
        // Friendly heads-up instead of silently dead cards: say the trip
        // needs location, and offer the one tap that fixes it.
        if (trip.denied || !trip.available)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Column(
              children: [
                Text(
                  trip.denied ? l.locationDenied : l.gpsOff,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.warning,
                      ),
                ),
                if (trip.denied)
                  TextButton(
                    onPressed: () => context.push('/permissions'),
                    child: Text(l.permissionFixLocation),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  /// Asks for confirmation before zeroing the odometer — the strings, the
  /// value and the notifier are captured up front so nothing touches
  /// [WidgetRef] after the await.
  Future<void> _confirmReset(
    BuildContext context,
    WidgetRef ref,
    double distanceKm,
  ) async {
    final l = ref.read(l10nProvider);
    final tripNotifier = ref.read(tripProvider.notifier);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l.resetTripConfirmTitle),
        content: Text(l.resetTripConfirmBody(distanceKm.toStringAsFixed(2))),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l.resetTrip),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      tripNotifier.resetTrip();
    }
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard({
    required this.title,
    required this.value,
    required this.unit,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final String unit;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = Theme.of(context).colorScheme.surface;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.28 : 0.22),
          width: 1.2,
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              color.withValues(alpha: isDark ? 0.12 : 0.08),
              surface,
            ),
            Color.alphaBlend(
              color.withValues(alpha: isDark ? 0.04 : 0.02),
              surface,
            ),
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    title,
                    softWrap: true,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: value,
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w800,
                          fontSize: 34,
                          height: 1.0,
                        ),
                  ),
                  TextSpan(
                    text: ' $unit',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: color.withValues(alpha: 0.8),
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
