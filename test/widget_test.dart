import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadow/main.dart';
import 'package:shadow/shadow/models.dart';
import 'package:shadow/shadow/protection_store.dart';
import 'package:shadow/shadow/shadow_platform.dart';
import 'package:shadow/snoop/core/tone_mapping.dart';
import 'package:shadow/snoop/core/verdict.dart';
import 'package:shadow/snoop/platform/ble.dart';
import 'package:shadow/snoop/platform/device_channel.dart';
import 'package:shadow/snoop/platform/net_channel.dart';
import 'package:shadow/snoop/platform/permissions.dart';
import 'package:shadow/snoop/scan/net_scanner.dart';
import 'package:shadow/snoop/services.dart';
import 'package:shadow/snoop/settings/settings_store.dart';
import 'package:theme/theme.dart';

class FakePlatform implements ShadowPlatform {
  final calls = <String>[];
  ShadowConfig config = const ShadowConfig();
  PlatformStatus statusValue = const PlatformStatus(bluetoothPermission: true, bluetoothOn: true);
  PlatformStatus afterRequest = const PlatformStatus(bluetoothPermission: true, bluetoothOn: true);
  List<AlertRecord> alertList = const [];

  @override
  Future<ShadowConfig> getConfig() async => config;

  @override
  Future<void> setProtection(bool on) async {
    calls.add('protection $on');
    config = ShadowConfig(protection: on, running: on);
  }

  @override
  Future<PlatformStatus> status() async => statusValue;

  @override
  Future<PlatformStatus> requestPermissions() async {
    calls.add('request');
    statusValue = afterRequest;
    return afterRequest;
  }

  @override
  Future<void> openPermission(String name) async => calls.add('open $name');

  @override
  Future<List<AlertRecord>> alerts() async => alertList;

  @override
  Future<void> ignore(List<String> ids) async => calls.add('ignore ${ids.join(',')}');

  @override
  Future<int> ignoredCount() async => 0;

  @override
  Future<void> clearIgnored() async => calls.add('clearIgnored');

  @override
  Future<void> clearData({bool includeIgnored = false}) async {
    calls.add('clear $includeIgnored');
    alertList = const [];
  }

  @override
  Stream<ScanUpdate> scan({int seconds = 90}) => const Stream.empty();
}

class FakeDevice implements Device {
  @override
  Stream<FieldSample> field() => const Stream.empty();
  @override
  Future<void> keepScreenOn(bool on) async {}
  @override
  Future<void> setTone(FeedbackParams p) async {}
  @override
  Future<void> stopTone() async {}
  @override
  Future<void> vibrate(int ms) async {}
}

class FakeNet implements NetPlatform {
  FakeNet(this.info);
  final NetInfo? info;
  @override
  Future<NetInfo?> networkInfo() async => info;
  @override
  Future<void> setMulticast(bool on) async {}
  @override
  Future<double?> ping(String ip, {int timeoutMs = 400}) async => null;
  @override
  Future<List<NsdHit>> browseServices(List<String> types, {int durationMs = 5000}) async => const [];
  @override
  Future<Map<String, String>> arpTable() async => const {};
}

class FakeScan implements NetworkScan {
  FakeScan(this.result);
  final NetScanResult? result;
  @override
  Future<NetScanResult?> run(NetInfo info, {void Function(ScanProgress)? onProgress}) async => result;
  @override
  void cancel() {}
}

class FakeBle implements BlePlatform {
  @override
  Future<bool> isSupported() async => true;
  @override
  Future<bool> ensureOn() async => true;
  @override
  Stream<List<BleHit>> scan(Duration duration) => Stream.value(const []);
  @override
  Future<void> stop() async {}
}

class FakePerms implements Permissions {
  @override
  Future<PermState> camera() async => PermState.granted;
  @override
  Future<PermState> bluetoothScan() async => PermState.granted;
  @override
  Future<void> openSettings() async {}
}

Services makeSnoopServices() {
  const info = NetInfo(ip: '192.168.1.5', prefix: 24, gateway: '192.168.1.1');
  return Services(
    settings: SettingsStore.memory(),
    device: FakeDevice(),
    net: FakeNet(info),
    scanner: FakeScan(null),
    ble: FakeBle(),
    permissions: FakePerms(),
  );
}

AlertRecord alert({bool ignored = false}) => AlertRecord(
      ts: DateTime(2026, 3, 9, 7, 5),
      entryId: 't1',
      type: 'apple_find_my',
      label: 'Apple Find My (AirTag or accessory)',
      durationMs: 45 * 60000,
      places: 2,
      rssi: -65,
      ignored: ignored,
      ids: const ['k:abc', 'a:AA'],
    );

void main() {
  group('ProtectionStore', () {
    test('turning on asks for permissions first and starts the service', () async {
      final p = FakePlatform()
        ..statusValue = const PlatformStatus()
        ..afterRequest = const PlatformStatus(bluetoothPermission: true, locationPermission: true, notifications: true);
      final s = ProtectionStore(p);
      await s.load();
      expect(await s.setProtection(true), isTrue);
      expect(p.calls, ['request', 'protection true']);
      expect(s.error, isNull);
    });

    test('no Bluetooth permission means no service and a message', () async {
      final p = FakePlatform()
        ..statusValue = const PlatformStatus()
        ..afterRequest = const PlatformStatus();
      final s = ProtectionStore(p);
      await s.load();
      expect(await s.setProtection(true), isFalse);
      expect(p.calls, ['request']);
      expect(s.error, contains('Nearby devices'));
    });

    test('ignoring an alert marks every alert with a shared id', () async {
      final p = FakePlatform()..alertList = [alert()];
      final s = ProtectionStore(p);
      await s.load();
      await s.ignoreAlert(s.alerts.single);
      expect(p.calls, ['ignore k:abc,a:AA']);
      expect(s.alerts.single.ignored, isTrue);
    });
  });

  group('Anti Stalker merged screens', () {
    testWidgets('Trackers tab and Hidden Cams tab both render inside UiShell', (tester) async {
      final snoop = makeSnoopServices();
      await tester.pumpWidget(ShadowApp(platform: FakePlatform(), snoopServices: snoop));
      await tester.pumpAndSettle();

      expect(find.text('Watch for trackers'), findsOneWidget);
      expect(find.text('Scan now'), findsOneWidget);
      expect(find.text('Hidden Cams'), findsOneWidget);

      await tester.tap(find.text('Hidden Cams'));
      await tester.pumpAndSettle();
      expect(find.text('1. Network scan'), findsOneWidget);
      expect(find.text('2. IR finder'), findsOneWidget);
      expect(find.text('3. Lens glint finder'), findsOneWidget);

      snoop.results.set(ScanKind.network, const ScanSummary(Verdict.alert, '1 likely camera'));
      await tester.pump();
      expect(find.text('1 likely camera'), findsOneWidget);
    });

    testWidgets('settings ends with Appearance and Updates without Developer section', (tester) async {
      await tester.pumpWidget(ShadowApp(platform: FakePlatform(), snoopServices: makeSnoopServices()));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.settings_rounded));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -2500));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(UiAppearanceSection), findsOneWidget);
      expect(find.byType(UiUpdateSection), findsOneWidget);
      expect(find.text('Developer'), findsNothing);
    });
  });
}
