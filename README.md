# Anti Stalker

Bluetooth tracker stalking alerts and 5-step hidden spy camera room detector.

**[Website](https://anti-stalker.itsash.in)** · **[Download APK](https://github.com/its-ash/anti-stalker/releases/latest/download/anti-stalker.apk)** · Get it in **[App Store](https://store.itsash.in)**

## Features

- **Tracker Stalking Protection**: background foreground service scans quietly every 3 minutes for Apple AirTag / Find My, Samsung SmartTag, Tile, Chipolo, and Google Find My Device trackers, alerting you when an unknown tracker travels with you across time and locations.
- **Scan Now & Hot/Cold Finder**: run a 90-second live Bluetooth LE scan and track down nearby tags with a smoothed hot/cold signal meter.
- **5-Step Hidden Camera Room Sweep**:
  1. **Network Scan**: discovers Wi-Fi cameras via mDNS, SSDP, ONVIF, RTSP/HTTP ports, and camera OUI prefixes.
  2. **IR Night-Vision Finder**: highlights infrared night-vision LEDs in dark rooms.
  3. **Lens Glint Finder**: uses the torch to highlight optical reflections from pinhole lenses.
  4. **Magnet Sweep**: uncalibrated 100 Hz magnetometer with pitch-mapped audio/haptic feedback for electronics behind mirrors and fixtures.
  5. **Bluetooth Camera Check**: flags camera-named and unnamed BLE advertisers nearby.
- **Where-to-Look Guide**: practical inspection checklist for smoke detectors, chargers, clocks, mirrors, and vents.
- **100% On-Device Privacy**: camera frames, location sightings, and network scans never leave your phone.

## Install

- **App Store**: install [App Store](https://store.itsash.in) once, then install and update Anti Stalker from it.
- **APK**: download the [latest APK](https://github.com/its-ash/anti-stalker/releases/latest/download/anti-stalker.apk) on your Android phone and open it.

## Develop

```bash
make run           # run on a connected device
make test          # flutter analyze + flutter test
make test-native   # JVM tests for tracker formats, alert rules, and scan session
make build         # release APK
make deploy        # bump version, build, tag, push, GitHub release (see store.mk)
```

## Release

`make deploy` follows `store.mk` and `store.json` to publish `anti-stalker.apk` to GitHub Releases.

## Project layout

```
lib/
├── main.dart
├── shadow/        # Bluetooth tracker detection, hot/cold finder math, protection store
├── snoop/         # 5-step hidden spy camera detector (network, IR, glint, magnet, BLE)
└── screens/       # 2-tab UiShell (Trackers, Hidden Cams) + unified Settings
android/app/src/main/kotlin/com/itsash/
├── shadow/        # BleScanner, ProtectionService, TrackerFormats, Ledger, MainActivity
└── snoop/         # MagnetStreamHandler, ToneGenerator, NetInfoReader, NsdBrowser
```

## License

MIT
