# Anti Stalker (`com.itsash.shadow`)

Unified anti-stalking and hidden spy camera safety app (merged from Anti Stalker/Shadow and Glint/Snoop).

## Architecture
- `lib/shadow/` + `android/app/src/main/kotlin/com/itsash/shadow/`: Bluetooth LE item tracker recognition (Apple Find My/AirTag, SmartTag, Tile, Chipolo, Google FMDN), background `ProtectionService`, sightings ledger, and hot/cold finder.
- `lib/snoop/` + `android/app/src/main/kotlin/com/itsash/snoop/`: 5-step hidden camera room sweep (LAN ONVIF/RTSP/SSDP/mDNS camera scan, IR LED finder, torch lens glint finder, uncalibrated magnetometer sweep with `ToneGenerator`, and BLE camera check).
- `lib/screens/home_screen.dart`: 2-tab `UiShell` (`Trackers`, `Hidden Cams`) + unified `SettingsScreen` ending with `UiAppearanceSection()` and `UiUpdateSection(storeId: 'anti-stalker')`.

## Commands
- `make test` — `flutter analyze && flutter test`
- `make test-native` — Kotlin JUnit tests (`TrackerFormatsTest`, `LedgerTest`, `ScanSessionTest`)
- `make build` — release arm64 APK
- `make deploy` — release via `store.mk`
