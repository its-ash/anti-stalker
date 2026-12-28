import 'package:flutter/material.dart';
import 'package:theme/theme.dart';

import 'screens/home_screen.dart';
import 'shadow/shadow_platform.dart';
import 'snoop/services.dart';
import 'snoop/settings/settings_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final snoopSettings = await SettingsStore.load();
  runApp(
    ShadowApp(
      platform: MethodChannelShadowPlatform(),
      snoopServices: Services.real(snoopSettings),
    ),
  );
}

class ShadowApp extends StatelessWidget {
  ShadowApp({
    super.key,
    required this.platform,
    Services? snoopServices,
  }) : snoopServices = snoopServices ?? Services.real(SettingsStore.memory());

  final ShadowPlatform platform;
  final Services snoopServices;

  @override
  Widget build(BuildContext context) {
    return UiApp(
      title: 'Anti Stalker',
      home: HomeScreen(
        platform: platform,
        snoopServices: snoopServices,
      ),
    );
  }
}
