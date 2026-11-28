import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/models/app_settings.dart';
import '../../../core/providers/device_status_provider.dart';
import '../../settings/providers/settings_provider.dart';
import '../models/dashboard_state.dart';
import '../providers/trip_provider.dart';
import 'big_numbers_dashboard.dart';
import 'dashboard_gauges.dart';
import 'engine_temperature_card.dart';
import 'feminine_gauges.dart';
import 'more_gauges.dart';
import 'premium_needle_gauge.dart';
import 'trip_cards.dart';
import 'voltage_delta_card.dart';

/// Builds the four primary dashboard readings in their fixed order:
/// engine temperature, battery voltage, speed, then distance.
///
/// The selected dashboard style is shared by the temperature and
/// battery-voltage gauges. The phone GPS trip cards keep
/// their existing data sources; only their placement is centralized here so
/// the normal and fullscreen dashboards cannot drift apart.
Widget buildGaugeArea(
  BuildContext context,
  WidgetRef ref, {
  required AppSettings settings,
  required DashboardState state,
  required AppL10n l,
  required void Function(String type) onOpenHud,
  bool compact = false,
}) {
  final settingsReady = ref.watch(
    settingsProvider.select((value) => value.value != null),
  );
  final device = settingsReady ? ref.watch(deviceStatusProvider).value : null;

  final connected = device?.connected ?? false;
  // The newer full-width gauge styles display Battery Voltage.
  final runtimeBatteryVoltage =
      connected ? device?.batteryData.voltage : null;
  final temperature = device?.temperatureData.engineTemperature ?? 0;
  final tempPercent = (temperature / 180).clamp(0.0, 1.0);
  final tempWarning = connected && temperature >= settings.engineTempCritical;

  if (settings.dashboardStyleName == 'big_numbers') {
    final trip = ref.watch(tripProvider);
    final batteryVoltage = runtimeBatteryVoltage;

    final bigNumbers = BigNumbersDashboard(
      temperature: connected ? temperature : null,
      voltageDifference: batteryVoltage,
      speed: trip.hasFix ? trip.speedKmh : null,
      distance: trip.hasFix ? trip.distanceKm : null,
      temperatureLabel: l.engineTemperature,
      voltageLabel: l.batteryVoltLabel,
      speedLabel: l.vehicleSpeed,
      distanceLabel: l.tripDistance,
      temperatureUnit: '°C',
      voltageUnit: 'V',
      speedUnit: l.kmh,
      distanceUnit: l.km,
    );

    // Reset-trip button must stay reachable in this style too.
    return _withTripReset(bigNumbers, compact: compact);
  }

  // Never render a disconnected device as a synthetic zero. The two phone
  // GPS cards remain in the layout, but their own provider supplies '--' until
  // a real fix exists.
  if (!connected) {
    return _UnavailableGaugeArea(l: l, compact: compact);
  }

  final style = settings.dashboardStyleName;
  if (style == 'rose' || style == 'lavender' || style == 'flamingo') {
    final trip = ref.watch(tripProvider);
    final batteryVoltage = runtimeBatteryVoltage;
    final common = _FeminineDashboardData(
      temperatureLabel: l.engineTempLabel,
      voltageLabel: l.batteryVoltLabel,
      speedLabel: l.vehicleSpeed,
      distanceLabel: l.tripDistance,
      temperature: temperature,
      voltageDelta: batteryVoltage,
      speed: trip.speedKmh,
      distance: trip.distanceKm,
      hasFix: trip.hasFix,
      onTemperatureTap: () => onOpenHud('temp'),
    );

    final feminine = switch (style) {
      'rose' => RoseDashboardStyle(
        temperatureLabel: common.temperatureLabel,
        voltageLabel: common.voltageLabel,
        speedLabel: common.speedLabel,
        distanceLabel: common.distanceLabel,
        temperature: common.temperature,
        voltageDelta: common.voltageDelta,
        speed: common.speed,
        distance: common.distance,
        hasFix: common.hasFix,
        onTemperatureTap: common.onTemperatureTap,
      ),
      'lavender' => LavenderDashboardStyle(
        temperatureLabel: common.temperatureLabel,
        voltageLabel: common.voltageLabel,
        speedLabel: common.speedLabel,
        distanceLabel: common.distanceLabel,
        temperature: common.temperature,
        voltageDelta: common.voltageDelta,
        speed: common.speed,
        distance: common.distance,
        hasFix: common.hasFix,
        onTemperatureTap: common.onTemperatureTap,
      ),
      _ => FlamingoDashboardStyle(
        temperatureLabel: common.temperatureLabel,
        voltageLabel: common.voltageLabel,
        speedLabel: common.speedLabel,
        distanceLabel: common.distanceLabel,
        temperature: common.temperature,
        voltageDelta: common.voltageDelta,
        speed: common.speed,
        distance: common.distance,
        hasFix: common.hasFix,
      ),
    };

    // Reset-trip button must stay reachable in these styles too.
    return _withTripReset(feminine, compact: compact);
  }

  final temperatureGauge = _buildTemperatureGauge(
    settings: settings,
    state: state,
    l: l,
    temperature: temperature,
    tempPercent: tempPercent,
    tempWarning: tempWarning,
    onOpenHud: onOpenHud,
  );

  final isHorizontalIndicator = style == 'led' || style == 'needle';

  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (isHorizontalIndicator) ...[
        temperatureGauge,
        const SizedBox(height: AppSpacing.md),
        VoltageDeltaCard(styleName: settings.dashboardStyleName),
      ] else
        ResponsivePrimaryReadings(
          temperature: temperatureGauge,
          voltageDifference: VoltageDeltaCard(
            styleName: settings.dashboardStyleName,
          ),
        ),
      const SizedBox(height: AppSpacing.md),
      TripCards(showControls: !compact),
    ],
  );
}

/// Adds the shared reset-trip control under a style that draws its own
/// speed/distance cards. Fullscreen (compact) keeps omitting it, as before.
Widget _withTripReset(Widget dashboard, {required bool compact}) {
  if (compact) return dashboard;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      dashboard,
      const SizedBox(height: AppSpacing.md),
      const TripResetControls(),
    ],
  );
}

class _FeminineDashboardData {
  const _FeminineDashboardData({
    required this.temperatureLabel,
    required this.voltageLabel,
    required this.speedLabel,
    required this.distanceLabel,
    required this.temperature,
    required this.voltageDelta,
    required this.speed,
    required this.distance,
    required this.hasFix,
    required this.onTemperatureTap,
  });

  final String temperatureLabel;
  final String voltageLabel;
  final String speedLabel;
  final String distanceLabel;
  final double temperature;
  final double? voltageDelta;
  final double speed;
  final double distance;
  final bool hasFix;
  final VoidCallback onTemperatureTap;
}

/// Uses a bounded minimum card width to choose between two columns and a
/// stacked layout. This lets ordinary portrait widths share a row without
/// forcing a fixed child width or creating horizontal overflow.
class ResponsivePrimaryReadings extends StatelessWidget {
  const ResponsivePrimaryReadings({
    super.key,
    required this.temperature,
    required this.voltageDifference,
  });

  /// The cards can wrap their labels at this width while keeping their gauge
  /// and value readable. The actual children remain Expanded and responsive.
  static const double minimumReadingWidth = 150;

  final Widget temperature;
  final Widget voltageDifference;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final sideBySide =
            constraints.hasBoundedWidth &&
            constraints.maxWidth >= minimumReadingWidth * 2 + AppSpacing.md;

        if (!sideBySide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              temperature,
              const SizedBox(height: AppSpacing.md),
              voltageDifference,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: temperature),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: voltageDifference),
          ],
        );
      },
    );
  }
}

/// Keeps the existing style picker meaningful while the second primary metric
/// is now the existing battery-voltage card instead of battery voltage.
Widget _buildTemperatureGauge({
  required AppSettings settings,
  required DashboardState state,
  required AppL10n l,
  required double temperature,
  required double tempPercent,
  required bool tempWarning,
  required void Function(String type) onOpenHud,
}) {
  switch (settings.dashboardStyleName) {
    case 'premium':
      return PremiumNeedleGauge(
        title: l.engineTempLabel,
        value: temperature,
        unit: '°C',
        min: 0,
        max: 180,
        warning: tempWarning,
        temperature: true,
        onTap: () => onOpenHud('temp'),
      );
    case 'racing':
      return RacingGauge(
        label: l.engineTempLabel,
        value: temperature,
        unit: '°C',
        percent: tempPercent,
        warning: tempWarning,
        onTap: () => onOpenHud('temp'),
      );

    case 'sporty':
      return SportyGauge(
        label: l.engineTempLabel,
        value: temperature,
        min: 0,
        max: 180,
        redlineValue: settings.engineTempCritical,
        unit: '°C',
        warning: tempWarning,
        onTap: () => onOpenHud('temp'),
      );

    case 'sweeper':
      return AudiSweeperGauge(
        label: l.engineTempLabel,
        value: temperature,
        unit: '°C',
        percent: tempPercent,
        gradientColors: [
          AppColors.neonCyan,
          AppColors.neonAmber,
          AppColors.neonRed,
        ],
        accentColor: tempWarning ? AppColors.neonRed : AppColors.neonMagenta,
        onTap: () => onOpenHud('temp'),
      );

    case 'led':
      return LedStripGauge(
        label: l.engineTempLabel,
        value: temperature,
        unit: '°C',
        percent: tempPercent,
        danger: tempWarning,
        onTap: () => onOpenHud('temp'),
      );

    case 'needle':
      return NeedleMeterGauge(
        label: l.engineTempLabel,
        value: temperature,
        unit: '°C',
        percent: tempPercent,
        danger: tempWarning,
        onTap: () => onOpenHud('temp'),
      );

    default:
      return EngineTemperatureCard(
        value: state.engineTemperature,
        temperature: temperature,
        warnValue: settings.engineTempWarning,
        criticalValue: settings.engineTempCritical,
      );
  }
}

class _UnavailableGaugeArea extends StatelessWidget {
  const _UnavailableGaugeArea({required this.l, required this.compact});

  final AppL10n l;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsivePrimaryReadings(
          temperature: _UnavailableGaugeCard(
            label: l.engineTempLabel,
            unit: '°C',
          ),
          voltageDifference: _UnavailableGaugeCard(
            label: l.batteryVoltLabel,
            unit: 'V',
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          l.realReadingsUnavailable,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        TripCards(showControls: !compact),
      ],
    );
  }
}

class _UnavailableGaugeCard extends StatelessWidget {
  const _UnavailableGaugeCard({required this.label, required this.unit});

  final String label;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: AppColors.textSecondary.withValues(alpha: 0.25),
        ),
      ),
      child: Padding(
        padding: AppSpacing.padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.bold,
                fontSize: 14,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              '-- $unit',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w900,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
