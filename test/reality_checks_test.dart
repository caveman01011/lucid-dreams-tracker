import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucidtracker/app/deep_links.dart';
import 'package:lucidtracker/features/reality_checks/reality_check_catalog.dart';
import 'package:lucidtracker/features/reality_checks/reality_check_config.dart';
import 'package:lucidtracker/features/reality_checks/reality_check_platform.dart';
import 'package:lucidtracker/features/reality_checks/reality_check_prompt_screen.dart';
import 'package:lucidtracker/features/reality_checks/reality_checks_screen.dart';
import 'package:material_ui/material_ui.dart';

class FakeRealityPlatform extends RealityCheckPlatform {
  FakeRealityPlatform({
    this.config = const RealityCheckConfig(),
    this.currentStatus = const RealityCheckStatus(
      triggersSupported: true,
      notificationsAllowed: true,
    ),
  });

  RealityCheckConfig config;
  RealityCheckStatus currentStatus;
  final calls = <String>[];

  @override
  Future<RealityCheckConfig> getConfig() async => config;
  @override
  Future<void> setConfig(RealityCheckConfig c) async {
    calls.add('setConfig');
    config = c;
  }

  @override
  Future<RealityCheckStatus> status() async => currentStatus;
  @override
  Future<void> openListenerSettings() async => calls.add('openListener');
  @override
  Future<void> requestNotifications() async => calls.add('requestNotif');
  @override
  Future<bool> tryNow() async {
    calls.add('tryNow');
    return true;
  }
}

Future<void> pumpScreen(WidgetTester tester, FakeRealityPlatform fake) async {
  // Tall enough that the whole settings list is built.
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [realityCheckPlatformProvider.overrideWithValue(fake)],
      child: const MaterialApp(home: RealityChecksScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('RealityCheckConfig', () {
    test('round-trips through the platform map', () {
      const c = RealityCheckConfig(
        enabled: true,
        triggers: {RealityTrigger.calls, RealityTrigger.whatsapp},
        randomPerDay: 4,
        windowStartMinute: 22 * 60,
        windowEndMinute: 60,
        cooldownMinutes: 60,
        checks: {RealityCheckKind.gravity, RealityCheckKind.reading},
      );
      expect(RealityCheckConfig.fromMap(c.toMap()), c);
    });

    test('ignores unknown triggers and clamps values', () {
      final c = RealityCheckConfig.fromMap({
        'enabled': true,
        'triggers': ['sms', 'pager'],
        'randomPerDay': 99,
        'windowStartMinute': -5,
      });
      expect(c.triggers, {RealityTrigger.sms});
      expect(c.randomPerDay, RealityCheckConfig.maxRandomPerDay);
      expect(c.windowStartMinute, 0);
      expect(c.windowEndMinute, 21 * 60);
      expect(c.checks, RealityCheckKind.defaults);
    });
  });

  test('notification deep link opens the reality-check prompt', () {
    expect(
      routeForDeepLink(Uri.parse('lucidtracker://reality-check')),
      '/reality-check',
    );
  });

  testWidgets('turning on starts with five random reminders a day', (
    tester,
  ) async {
    final fake = FakeRealityPlatform();
    await pumpScreen(tester, fake);
    expect(find.text('Phone calls'), findsNothing);

    await tester.tap(find.text('Remind me to do reality checks'));
    await tester.pumpAndSettle();

    expect(fake.config.enabled, isTrue);
    expect(fake.config.randomPerDay, 5);
    expect(fake.config.triggers, isEmpty);
    expect(find.text('5 a day'), findsOneWidget);
    expect(find.text('Phone calls'), findsOneWidget);
  });

  testWidgets('asks for notifications when they are off', (tester) async {
    final fake = FakeRealityPlatform(
      currentStatus: const RealityCheckStatus(triggersSupported: true),
    );
    await pumpScreen(tester, fake);
    await tester.tap(find.text('Remind me to do reality checks'));
    await tester.pumpAndSettle();
    expect(fake.calls, contains('requestNotif'));
    expect(find.textContaining('Notifications are off'), findsOneWidget);
  });

  testWidgets('a call trigger shows the disclosure before Settings', (
    tester,
  ) async {
    final fake = FakeRealityPlatform(config: RealityCheckConfig.starter);
    await pumpScreen(tester, fake);

    await tester.tap(find.text('Phone calls'));
    await tester.pumpAndSettle();
    expect(find.text('Notice calls and messages'), findsOneWidget);
    expect(fake.calls, isNot(contains('openListener')));

    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(fake.config.triggers, isEmpty);

    await tester.tap(find.text('Phone calls'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(fake.config.triggers, {RealityTrigger.calls});
    expect(fake.calls, contains('openListener'));
    expect(find.textContaining('Needs notification access'), findsOneWidget);
  });

  testWidgets('no disclosure once access is granted', (tester) async {
    final fake = FakeRealityPlatform(
      config: RealityCheckConfig.starter,
      currentStatus: const RealityCheckStatus(
        triggersSupported: true,
        listenerAccess: true,
        notificationsAllowed: true,
      ),
    );
    await pumpScreen(tester, fake);
    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    expect(find.text('Notice calls and messages'), findsNothing);
    expect(fake.config.triggers, {RealityTrigger.whatsapp});
  });

  testWidgets('iPhone explains that triggers are not available', (
    tester,
  ) async {
    final fake = FakeRealityPlatform(
      config: RealityCheckConfig.starter,
      currentStatus: const RealityCheckStatus(notificationsAllowed: true),
    );
    await pumpScreen(tester, fake);
    expect(find.text('Phone calls'), findsNothing);
    expect(find.text('Not available on this phone'), findsOneWidget);
  });

  testWidgets('choosing checks keeps at least one', (tester) async {
    final fake = FakeRealityPlatform(
      config: RealityCheckConfig.starter.copyWith(
        checks: {RealityCheckKind.hands},
      ),
    );
    await pumpScreen(tester, fake);
    await tester.tap(find.text('Float'));
    await tester.pumpAndSettle();
    expect(fake.config.checks, {
      RealityCheckKind.hands,
      RealityCheckKind.gravity,
    });

    await tester.tap(find.text('Float'));
    await tester.tap(find.text('Look at your hands'));
    await tester.pumpAndSettle();
    expect(fake.config.checks, {RealityCheckKind.hands});
  });

  testWidgets('prompt walks through the checks and ends on the mantra', (
    tester,
  ) async {
    final fake = FakeRealityPlatform(
      config: RealityCheckConfig.starter.copyWith(
        checks: {RealityCheckKind.nose, RealityCheckKind.change},
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [realityCheckPlatformProvider.overrideWithValue(fake)],
        child: const MaterialApp(home: RealityCheckPromptScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Am I dreaming?'), findsOneWidget);
    expect(find.text('Nose plug'), findsOneWidget);
    expect(find.text('Change something'), findsOneWidget);
    expect(find.text('Look at your hands'), findsNothing);
    await tester.scrollUntilVisible(find.text(realityCheckMantra), 200);
    expect(find.text(realityCheckMantra), findsOneWidget);
    expect(find.textContaining("I'm awake"), findsNothing);
  });
}
