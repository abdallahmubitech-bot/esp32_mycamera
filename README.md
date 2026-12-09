# CamPulse

CamPulse is a Flutter 3.27+ (Flutter 3.x), Material 3 ESP32-CAM monitor and local-network hardware controller. It uses Riverpod with feature-oriented models, providers, services, screens, and reusable widgets. Dark mode is the default; the preference is persisted alongside camera profiles.

## Run the app

1. Install Flutter 3.27+ and an Android/iOS toolchain. This source repository includes the requested native config files but not generated Gradle wrapper/Xcode project scaffolding. Generate platform scaffolding once, then reapply/check the CamPulse manifest and plist entries shown below:

   ```sh
   flutter create . --platforms=android,ios
   flutter pub get
   flutter run
   ```

2. Connect the phone and ESP32-CAM to the same Wi-Fi/LAN. In CamPulse, tap **Add** in the camera selector, give the camera a label and enter its IPv4 address, e.g. `192.168.1.45`. Saved camera profiles and the selected profile survive app restarts.

Run tests with `flutter test`.

## Included capabilities

- Validated IPv4 camera profiles, persistent profile switching, 8-second `/status` health checks, timeout-aware reconnect, latency, and offline/connecting/connected status.
- MJPEG live feed on port 81, pinch zoom, selectable Fit/4:3/16:9 viewport, retry affordance, loading/error states, fullscreen landscape, and responsive portrait versus split landscape/tablet control layout.
- Debounced 0–180 LED intensity control, snapshot preview and gallery save, frame-size selection, horizontal mirror/vertical flip, relay trigger, and haptic feedback.
- Dark/light appearance and local persistence with `shared_preferences`.

The `flutter_mjpeg` 2.0.4 source from [mylisabox/flutter_mjpeg](https://github.com/mylisabox/flutter_mjpeg) is locally patched under `third_party/flutter_mjpeg` for its outdated pre-Dart-3 SDK constraint; it retains the upstream BSD license and API. Pub resolves the requested `flutter_mjpeg: ^2.0.4` dependency through that local override so current Dart 3 toolchains can build it.

## Native permissions and local HTTP

The app intentionally accesses a camera over plain HTTP on the private LAN. Android needs Internet and cleartext traffic enabled. For Android, preserve these entries in the `<manifest>` and `<application>` elements:

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.READ_MEDIA_IMAGES" />
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32" />
<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="28" />
<!-- on <application> -->
android:usesCleartextTraffic="true"
```

For iOS, preserve these keys in `ios/Runner/Info.plist`:

```xml
<key>NSAppTransportSecurity</key>
<dict>
    <key>NSAllowsLocalNetworking</key>
    <true/>
</dict>
<key>NSPhotoLibraryAddUsageDescription</key>
<string>CamPulse saves camera snapshots to your photo library when you choose Save.</string>
```

`Gal` requests photo-library access at save time. The app does not request broad photo-library read access. Local HTTP has no transport encryption or authentication: keep the camera on a trusted network and do not expose these endpoints to the public internet.

## ESP32-CAM firmware contract

CamPulse expects these endpoints from firmware (the stream server is commonly started on port 81):

| Request | Expected behavior |
| --- | --- |
| `GET http://<IP>/status` | Return HTTP 2xx when the camera is available. A small JSON body such as `{"status":"ok"}` is recommended. |
| `GET http://<IP>:81/stream` | Return a continuous `multipart/x-mixed-replace` MJPEG stream. |
| `GET http://<IP>/capture` | Return a JPEG still image with `Content-Type: image/jpeg`. |
| `GET http://<IP>/control?var=led_intensity&val=0..180` | Set LED/flash brightness; firmware should clamp to 0–180. |
| `GET http://<IP>/control?var=framesize&val=5,8,9,11` | Set QVGA, VGA, SVGA, or HD respectively (ESP32 camera `framesize_t` values). |
| `GET http://<IP>/control?var=hmirror&val=0|1` and `vflip` | Disable/enable horizontal mirror and vertical flip. |
| `GET http://<IP>/control?var=relay&val=0|1` | Deactivate/activate the configured auxiliary GPIO relay. |

Firmware should answer control requests promptly with HTTP 2xx, configure the relay pin for the actual hardware (including safe boot state and suitable driver/isolation), and avoid exposing an unauthenticated GPIO endpoint outside a trusted LAN. CamPulse sends only HTTP GETs for controls as specified above.

## Project layout

```text
lib/
  main.dart
  models/                 # camera profiles and immutable UI state
  providers/               # Riverpod controller, persistence and health polling
  screens/                 # responsive dashboard and interaction flows
  services/                # HTTP API and URL construction
  widgets/                 # status pill and MJPEG viewport
android/app/src/main/AndroidManifest.xml
ios/Runner/Info.plist
test/services/             # API validation and endpoint tests
third_party/flutter_mjpeg/ # Dart 3 compatible local override of upstream 2.0.4
```
