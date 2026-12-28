import 'package:flutter/material.dart';
import 'package:theme/theme.dart';

import '../snoop/core/verdict.dart';
import '../snoop/screens/ble_screen.dart';
import '../snoop/screens/guide_screen.dart';
import '../snoop/screens/help_screen.dart' as snoop_help;
import '../snoop/screens/light_screen.dart';
import '../snoop/screens/magnet_screen.dart';
import '../snoop/screens/network_screen.dart';
import '../snoop/services.dart';
import '../snoop/widgets/verdict_pill.dart';

class _Check {
  const _Check(this.kind, this.title, this.about, this.icon, this.open);

  final ScanKind kind;
  final String title;
  final String about;
  final IconData icon;
  final Widget Function(Services) open;
}

final _checks = <_Check>[
  _Check(
    ScanKind.network,
    '1. Network scan',
    'Find cameras on the room Wi-Fi',
    Icons.wifi_find_rounded,
    (s) => NetworkScreen(services: s),
  ),
  _Check(
    ScanKind.ir,
    '2. IR finder',
    'Lights off: spot night-vision LEDs',
    Icons.visibility_rounded,
    (s) => LightScreen(services: s, mode: LightMode.ir),
  ),
  _Check(
    ScanKind.glint,
    '3. Lens glint finder',
    'Torch on: spot lens reflections',
    Icons.flashlight_on_rounded,
    (s) => LightScreen(services: s, mode: LightMode.glint),
  ),
  _Check(
    ScanKind.magnet,
    '4. Magnet sweep',
    'Find electronics behind mirrors and walls',
    Icons.sensors_rounded,
    (s) => MagnetScreen(services: s),
  ),
  _Check(
    ScanKind.bluetooth,
    '5. Bluetooth scan',
    'List nearby unnamed or camera-like devices',
    Icons.bluetooth_searching_rounded,
    (s) => BleScreen(services: s),
  ),
];

/// Guided 5-step hidden spy camera room sweep.
class HiddenCamsTab extends StatelessWidget {
  const HiddenCamsTab({super.key, required this.services});

  final Services services;

  void _open(BuildContext context, Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: services.results,
      builder: (context, _) {
        final r = services.results;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(UiSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Overview(results: r),
              const UiGap(UiSpace.lg),
              UiListGroup(
                header: 'Checklist',
                footer: 'Do them in order. Each one catches things the others miss.',
                children: [
                  for (final c in _checks)
                    UiListTile(
                      c.title,
                      subtitle: r.of(c.kind).verdict == Verdict.notRun ? c.about : r.of(c.kind).text,
                      icon: c.icon,
                      iconStatus: verdictStatus(r.of(c.kind).verdict) == UiStatus.neutral
                          ? UiStatus.accent
                          : verdictStatus(r.of(c.kind).verdict),
                      trailing: VerdictPill(r.of(c.kind).verdict),
                      onTap: () => _open(context, c.open(services)),
                    ),
                ],
              ),
              const UiGap(UiSpace.lg),
              UiListGroup(
                header: 'Guides',
                children: [
                  UiListTile(
                    'Where to look',
                    subtitle: 'Smoke detectors, chargers, clocks, mirrors and other usual hiding spots',
                    icon: Icons.travel_explore_rounded,
                    chevron: true,
                    onTap: () => _open(context, const GuideScreen()),
                  ),
                  UiListTile(
                    'Camera sweep help and limits',
                    subtitle: 'What each scan can and cannot find',
                    icon: Icons.help_outline_rounded,
                    chevron: true,
                    onTap: () => _open(context, const snoop_help.HelpScreen()),
                  ),
                ],
              ),
              if (r.doneCount > 0) ...[
                const UiGap(UiSpace.lg),
                UiButton(
                  'Start a new check',
                  icon: Icons.restart_alt_rounded,
                  variant: UiButtonVariant.secondary,
                  expand: true,
                  onPressed: r.reset,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.results});

  final ScanResults results;

  @override
  Widget build(BuildContext context) {
    final done = results.doneCount;
    final total = ScanKind.values.length;
    final overall = results.overall;
    const caution = 'No app can prove a room is clear. Use these checks together with a careful look.';
    switch (overall) {
      case Verdict.notRun:
        return const UiAlert(
          'Check the room in five quick steps, starting with the network scan. $caution',
          title: 'Hidden camera check',
          status: UiStatus.info,
          icon: Icons.shield_outlined,
        );
      case Verdict.clear:
        return UiAlert(
          '$done of $total checks done and nothing suspicious so far. $caution',
          title: 'Nothing found yet',
          status: UiStatus.success,
        );
      case Verdict.review:
        return UiAlert(
          '$done of $total checks done. Some results are worth a closer look in person.',
          title: 'Worth checking',
          status: UiStatus.warning,
        );
      case Verdict.alert:
        return UiAlert(
          '$done of $total checks done. At least one scan found a strong sign. Look at the spot in person.',
          title: 'Something needs a look',
          status: UiStatus.danger,
        );
    }
  }
}
