import 'package:flutter/material.dart';
import 'package:theme/theme.dart';

import '../shadow/format.dart';
import '../shadow/protection_store.dart';
import '../shadow/shadow_platform.dart';
import 'history_screen.dart';
import 'scan_screen.dart';

/// Tracker protection switch, Scan now, and recent stalking warnings.
class TrackersTab extends StatelessWidget {
  const TrackersTab({
    super.key,
    required this.store,
    required this.platform,
    required this.onReload,
  });

  final ProtectionStore store;
  final ShadowPlatform platform;
  final VoidCallback onReload;

  Future<void> _push(BuildContext context, Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (!context.mounted) return;
    onReload();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final c = store.config;
        final s = store.status;
        final recent = store.alerts.where((a) => !a.ignored).take(3).toList();
        return SingleChildScrollView(
          padding: const EdgeInsets.all(UiSpace.lg),
          child: UiColumn(
            gap: UiSpace.lg,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              UiListGroup(
                header: 'Background protection',
                footer: 'Scans for trackers for 20 seconds every few minutes, even with the screen off, and warns you '
                    'when one keeps showing up as you move. Data stays on this phone.',
                children: [
                  UiSwitchTile(
                    'Watch for trackers',
                    subtitle: c.protection ? 'On. Checking every few minutes.' : 'Off',
                    icon: Icons.shield_rounded,
                    status: c.protection ? UiStatus.success : UiStatus.neutral,
                    value: c.protection,
                    onChanged: store.busy ? null : (v) => store.setProtection(v),
                  ),
                ],
              ),
              if (store.error != null)
                UiAlert(
                  store.error!,
                  status: UiStatus.warning,
                  action: UiButton(
                    s.bluetoothPermission ? 'Bluetooth settings' : 'App settings',
                    size: UiSize.sm,
                    variant: UiButtonVariant.secondary,
                    onPressed: () => platform.openPermission(s.bluetoothPermission ? 'bluetooth' : 'app'),
                  ),
                ),
              if (c.protection && !s.locationPermission)
                UiAlert(
                  'Location is not allowed. Without it Anti Stalker cannot tell if a tracker moved with you, so it waits '
                  'about 2 hours before it warns.',
                  status: UiStatus.info,
                  action: UiButton(
                    'Allow location',
                    size: UiSize.sm,
                    variant: UiButtonVariant.secondary,
                    onPressed: store.requestPermissions,
                  ),
                ),
              if (c.protection && !s.notifications)
                UiAlert(
                  'Notifications are off, so you would not see a warning.',
                  status: UiStatus.warning,
                  action: UiButton(
                    'Allow notifications',
                    size: UiSize.sm,
                    variant: UiButtonVariant.secondary,
                    onPressed: store.requestPermissions,
                  ),
                ),
              if (c.protection && !s.batteryOptimizationsIgnored)
                UiListGroup(
                  children: [
                    UiListTile(
                      'Keep running in the background',
                      subtitle: 'Some phones stop background apps. Exclude Anti Stalker from battery optimization.',
                      icon: Icons.battery_saver_rounded,
                      iconStatus: UiStatus.warning,
                      chevron: true,
                      onTap: () => platform.openPermission('battery'),
                    ),
                  ],
                ),
              UiButton(
                'Scan now',
                icon: Icons.radar_rounded,
                size: UiSize.lg,
                expand: true,
                onPressed: () => _push(context, ScanScreen(platform: platform)),
              ),
              if (recent.isEmpty)
                const UiEmptyState(
                  title: 'No warnings',
                  message: 'No tracker has been flagged yet. Switch on protection to keep watching.',
                  icon: Icons.verified_user_rounded,
                  compact: true,
                )
              else
                UiListGroup(
                  header: 'Recent warnings',
                  children: [
                    for (final a in recent)
                      UiListTile(
                        a.label,
                        subtitle: alertSummary(a),
                        icon: Icons.warning_amber_rounded,
                        iconStatus: UiStatus.danger,
                        chevron: true,
                        onTap: () => _push(context, HistoryScreen(store: store)),
                      ),
                  ],
                ),
              if (store.alerts.isNotEmpty)
                UiButton(
                  'All warnings',
                  icon: Icons.history_rounded,
                  variant: UiButtonVariant.ghost,
                  onPressed: () => _push(context, HistoryScreen(store: store)),
                ),
            ],
          ),
        );
      },
    );
  }
}
