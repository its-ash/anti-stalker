import 'package:flutter/material.dart';
import 'package:theme/theme.dart';

import '../shadow/protection_store.dart';
import '../shadow/shadow_platform.dart';
import '../snoop/screens/help_screen.dart' as snoop_help;
import '../snoop/services.dart';
import 'help_screen.dart' as shadow_help;
import 'hidden_cams_tab.dart';
import 'settings_screen.dart';
import 'trackers_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.platform,
    required this.snoopServices,
  });

  final ShadowPlatform platform;
  final Services snoopServices;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _navItems = [
    UiNavItem(Icons.radar_outlined, 'Trackers', selectedIcon: Icons.radar_rounded),
    UiNavItem(Icons.videocam_off_outlined, 'Hidden Cams', selectedIcon: Icons.videocam_off_rounded),
  ];

  int _tab = 0;
  late final ProtectionStore _store = ProtectionStore(widget.platform);
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _store.load();
    _lifecycle = AppLifecycleListener(onResume: _store.load);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _store.dispose();
    super.dispose();
  }

  Future<void> _push(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (!mounted) return;
    _store.load();
  }

  @override
  Widget build(BuildContext context) {
    final title = _tab == 0 ? 'Anti Stalker' : 'Hidden Camera Sweep';
    return UiShell(
      items: _navItems,
      index: _tab,
      onChanged: (i) => setState(() => _tab = i),
      appBar: UiAppBar(
        title: title,
        actions: [
          UiIconButton(
            Icons.help_outline_rounded,
            tooltip: 'How it works',
            onPressed: () => _push(
              _tab == 0 ? const shadow_help.HelpScreen() : const snoop_help.HelpScreen(),
            ),
          ),
          UiIconButton(
            Icons.settings_rounded,
            tooltip: 'Settings',
            onPressed: () => _push(
              SettingsScreen(
                store: _store,
                snoopSettings: widget.snoopServices.settings,
              ),
            ),
          ),
        ],
      ),
      pages: [
        TrackersTab(
          store: _store,
          platform: widget.platform,
          onReload: _store.load,
        ),
        HiddenCamsTab(services: widget.snoopServices),
      ],
    );
  }
}
