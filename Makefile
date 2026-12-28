STORE_ID := anti-stalker

.PHONY: run build clean test test-native

run:
	flutter pub get && flutter run

build:
	flutter pub get && flutter build apk --release --target-platform android-arm64

test:
	flutter analyze && flutter test

# JVM unit tests for the Kotlin tracker formats, ledger/alert rules and scan session (needs one `make build` first).
# Uses Flutter's JDK: a newer system JDK breaks the Android Gradle build.
test-native:
	J=$$(flutter doctor -v 2>/dev/null | sed -n 's/.*Java binary at: \(.*\)\/bin\/java.*/\1/p' | head -1); \
	cd android && JAVA_HOME="$$J" ./gradlew :app:testDebugUnitTest

clean:
	flutter clean
	rm -rf dist

# deploy, release, bump, store-check, store-meta, version
EXTRA_ASSETS := dist/shadow.apk dist/snoop.apk dist/glint.apk dist/lookout.apk
RELEASE_DEPS := legacy-asset

legacy-asset:
	@mkdir -p dist && cp "$(APK)" dist/shadow.apk && cp "$(APK)" dist/snoop.apk && cp "$(APK)" dist/glint.apk && cp "$(APK)" dist/lookout.apk

include store.mk
