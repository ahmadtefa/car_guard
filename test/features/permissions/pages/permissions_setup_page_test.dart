import 'package:car_guard/core/models/app_settings.dart';
import 'package:car_guard/core/services/storage_service.dart';
import 'package:car_guard/features/permissions/models/permission_step.dart';
import 'package:car_guard/features/permissions/pages/permissions_setup_page.dart';
import 'package:car_guard/features/permissions/providers/permission_setup_provider.dart';
import 'package:car_guard/features/settings/providers/settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../providers/permission_setup_provider_test.dart'
    show FakePermissionSetupService, FakeStorageService;

class _ArabicSettingsNotifier extends SettingsNotifier {
  @override
  Future<AppSettings> build() async =>
      const AppSettings(languageName: 'ar');
}

Future<void> _pumpPage(
  WidgetTester tester, {
  required FakePermissionSetupService service,
  FakeStorageService? storage,
  bool firstRun = true,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        permissionSetupServiceProvider.overrideWithValue(service),
        storageServiceProvider.overrideWithValue(
          storage ?? FakeStorageService(),
        ),
        settingsProvider.overrideWith(_ArabicSettingsNotifier.new),
      ],
      child: MaterialApp(home: PermissionsSetupPage(firstRun: firstRun)),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('explains the three permissions in Arabic', (tester) async {
    await _pumpPage(tester, service: FakePermissionSetupService());

    expect(find.text('أذونات التطبيق'), findsOneWidget);
    expect(find.text('الموقع (GPS)'), findsOneWidget);
    expect(find.text('الإشعارات'), findsOneWidget);
    expect(find.text('إلغاء تحسين البطارية'), findsOneWidget);
    // All three start denied, so each row offers the grant action.
    expect(find.widgetWithText(TextButton, 'السماح'), findsNWidgets(3));
    expect(find.text('غير مفعّل'), findsNWidgets(3));
  });

  testWidgets('a permission the Android version does not have says so',
      (tester) async {
    await _pumpPage(
      tester,
      service: FakePermissionSetupService(sdkLevel: 30),
    );

    expect(find.text('مش مطلوب على الإصدار ده'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'السماح'), findsNWidgets(2));
  });

  testWidgets('granting a permission flips its state and drops the action',
      (tester) async {
    final service = FakePermissionSetupService(
      grantOnRequest: {PermissionStep.location: PermissionGrantState.granted},
    );
    await _pumpPage(tester, service: service);

    // The first "السماح" belongs to location, the first row.
    await tester.tap(find.widgetWithText(TextButton, 'السماح').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('مفعّل'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'السماح'), findsNWidgets(2));
    expect(service.requestCount, 1);
  });

  testWidgets('a blocked permission points at the system settings',
      (tester) async {
    final service = FakePermissionSetupService(
      states: {
        PermissionStep.location: PermissionGrantState.granted,
        PermissionStep.notifications: PermissionGrantState.granted,
        PermissionStep.batteryExemption: PermissionGrantState.permanentlyDenied,
      },
    );
    await _pumpPage(tester, service: service);

    expect(find.text('مرفوض'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'فتح الإعدادات'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(service.settingsOpened, 1);
  });

  testWidgets('skipping lets the user in and remembers the screen was shown',
      (tester) async {
    final storage = FakeStorageService();
    await _pumpPage(
      tester,
      service: FakePermissionSetupService(),
      storage: storage,
    );

    expect(storage.values[permissionsIntroSeenStorageKey], isNull);

    // The skip sits under the three cards, so scroll it into view first.
    await tester.scrollUntilVisible(
      find.text('تخطي دلوقتي'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('تخطي دلوقتي'));
    await tester.pump();

    expect(storage.values[permissionsIntroSeenStorageKey], 'true');
  });

  testWidgets('when everything is granted the primary button says so',
      (tester) async {
    await _pumpPage(
      tester,
      service: FakePermissionSetupService(
        states: {
          PermissionStep.location: PermissionGrantState.granted,
          PermissionStep.notifications: PermissionGrantState.granted,
          PermissionStep.batteryExemption: PermissionGrantState.granted,
        },
      ),
    );

    expect(find.text('تمام، يلا نبدأ'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'السماح'), findsNothing);
    expect(find.text('مفعّل'), findsNWidgets(3));
  });

  testWidgets('the settings entry point has no skip and no first-run lead',
      (tester) async {
    await _pumpPage(
      tester,
      service: FakePermissionSetupService(),
      firstRun: false,
    );

    expect(find.text('تخطي دلوقتي'), findsNothing);
    expect(find.text('رجوع'), findsOneWidget);
    expect(find.text('الموقع (GPS)'), findsOneWidget);
  });

  testWidgets('fits a small phone in RTL without overflowing', (tester) async {
    tester.view.physicalSize = const Size(320 * 2, 640 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final overflowErrors = <FlutterErrorDetails>[];
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) {
        overflowErrors.add(details);
      }
    };

    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            permissionSetupServiceProvider.overrideWithValue(
              FakePermissionSetupService(),
            ),
            storageServiceProvider.overrideWithValue(FakeStorageService()),
            settingsProvider.overrideWith(_ArabicSettingsNotifier.new),
          ],
          // MaterialApp installs its own Directionality, so RTL has to be
          // applied through its builder to take effect.
          child: MaterialApp(
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            ),
            home: const PermissionsSetupPage(firstRun: true),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    } finally {
      FlutterError.onError = previousOnError;
    }

    expect(overflowErrors, isEmpty);
    expect(find.text('الموقع (GPS)'), findsOneWidget);
  });
}
