# Flutter Platform Interop

A single-page Flutter application demonstrating all **5 Flutter-to-Native platform interop mechanisms** side by side in interactive container cards, each displaying the live data source, native output, inputs, and action controls.

## Overview of the 5 Interop Cards

| # | Mechanism | Direction / Mode | Channel / Target | Implementation |
|---|-----------|------------------|------------------|----------------|
| 1 | **MethodChannel** | Async, 1 Request -> 1 Response | `com.app/battery` (`getBatteryLevel`) | Reads Android battery percentage via `BatteryManager` |
| 2 | **EventChannel** | Async Continuous Stream (Native -> Dart) | `com.app/charging_status` | Streams `ACTION_BATTERY_CHANGED` events + 2s heartbeat |
| 3 | **BasicMessageChannel** | Async Bi-Directional (`StringCodec`) | `com.app/chat` | Sends string messages to native, gets ACK reply + native push |
| 4 | **Pigeon** | Compile-Time Type-Safe HostApi | `BiometricApi.authenticate(reason)` | Invokes Android `BiometricPrompt` (with emulator `AlertDialog` fallback) |
| 5 | **FFIgen / Native C** | Synchronous Direct Native Call | `libmath.so` (`add`, `multiply`) | Calls compiled C functions via `dart:ffi` with zero serialization |

---

## File-by-File Summary of Changes & Reasons

### Dependencies & Code Generation Config
- **`pubspec.yaml`** & **`pubspec.lock`** *(Modified)*
  - **Change**: Added `pigeon: ^31.0.0` and `ffigen: ^23.0.0` to `dev_dependencies`.
  - **Reason**: Enables type-safe Pigeon channel generation and automated Dart FFI binding generation from C headers.
- **`pigeons/biometric_api.dart`** *(Added)*
  - **Change**: Defined `@HostApi() abstract class BiometricApi` with `@async bool authenticate(String reason)` and configured Dart, Kotlin, and Swift output paths.
  - **Reason**: Provides a single compile-time schema so Dart and native host code stay strictly typed without manual channel/method string matching.
- **`ffigen.yaml`** *(Added)*
  - **Change**: Configured `ffigen` to parse `android/app/src/main/cpp/native_math.h` and emit `lib/ffi/native_math_bindings.g.dart`.
  - **Reason**: Generates `NativeMathBindings` automatically from the C header instead of hand-writing `DynamicLibrary.lookup` boilerplate.

### Generated Bindings
- **`lib/pigeon/biometric_api.g.dart`** *(Generated)*
  - **Change**: Auto-generated Dart `BiometricApi` client class using Pigeon's `StandardMessageCodec`.
  - **Reason**: Exposes `Future<bool> authenticate(String reason)` in Flutter with compile-time type safety.
- **`android/app/src/main/kotlin/com/example/flutter_platform_interop/BiometricApi.g.kt`** *(Generated)*
  - **Change**: Auto-generated Kotlin `BiometricApi` interface (`suspend fun authenticate(reason: String): Boolean`) and `BiometricApi.setUp(...)`.
  - **Reason**: Binds the Pigeon channel on Android using Kotlin coroutines.
- **`ios/Runner/BiometricApi.g.swift`** *(Generated)*
  - **Change**: Auto-generated Swift `BiometricApi` protocol and setup helper.
  - **Reason**: Keeps iOS Pigeon protocol definitions aligned with the shared schema.
- **`lib/ffi/native_math_bindings.g.dart`** *(Generated)*
  - **Change**: Auto-generated `NativeMathBindings` class wrapping `add(int a, int b)` and `multiply(int a, int b)` over `dart:ffi`.
  - **Reason**: Allows synchronous, zero-serialization C calls from Dart.

### Native C Library & Android Configuration
- **`android/app/src/main/cpp/native_math.h`** *(Added)*
  - **Change**: Declared `int32_t add(int32_t a, int32_t b)` and `int32_t multiply(int32_t a, int32_t b)` with `extern "C"`.
  - **Reason**: Shared header used by both the C compiler and `ffigen`.
- **`android/app/src/main/cpp/native_math.c`** *(Added)*
  - **Change**: Implemented the C `add` and `multiply` functions.
  - **Reason**: Provides real native C code compiled into `libmath.so` for the FFI card.
- **`android/app/src/main/cpp/CMakeLists.txt`** *(Added)*
  - **Change**: Configured CMake to compile `native_math.c` into shared library `math` (`libmath.so`).
  - **Reason**: Integrates native C compilation into the Android Gradle build.
- **`android/app/build.gradle.kts`** *(Modified)*
  - **Change**: Added `externalNativeBuild { cmake { path = file("src/main/cpp/CMakeLists.txt") } }` and dependencies `org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0` and `androidx.biometric:biometric:1.1.0`.
  - **Reason**: Compiles `libmath.so` with NDK/CMake, supports Pigeon's coroutine `suspend` API, and provides Android `BiometricPrompt` / `BiometricManager`.
- **`android/app/src/main/AndroidManifest.xml`** *(Modified)*
  - **Change**: Added `<uses-permission android:name="android.permission.USE_BIOMETRIC" />`.
  - **Reason**: Grants the Android biometric permission required by `BiometricPrompt`.
- **`android/app/src/main/kotlin/com/example/flutter_platform_interop/MainActivity.kt`** *(Modified)*
  - **Change**: Extended `FlutterFragmentActivity` and implemented `BiometricApi`; registered `MethodChannel("com.app/battery")`, `EventChannel("com.app/charging_status")`, `BasicMessageChannel("com.app/chat", StringCodec.INSTANCE)`, and `BiometricApi.setUp`. Added `BiometricPrompt` handling with a native `AlertDialog` fallback when no biometrics/PIN are enrolled on an emulator.
  - **Reason**: Supplies the live Android native implementations backing all channel and Pigeon cards.

### Flutter Application & Tests
- **`lib/services/platform_interop_service.dart`** *(Added)*
  - **Change**: Added `FfiMathResult`, `PlatformInteropGateway`, and `PlatformInteropService` encapsulating all 5 bridges (`MethodChannel`, `EventChannel`, `BasicMessageChannel`, `BiometricApi`, and `NativeMathBindings`).
  - **Reason**: Separates platform interop calls from UI widgets and enables clean test mocking via `PlatformInteropGateway`.
- **`lib/widgets/interop_card.dart`** *(Added)*
  - **Change**: Created the reusable `InteropCard` widget displaying the card number, title, mode badge, data source banner, live output, optional input controls, and action button.
  - **Reason**: Avoids duplicating card layout code across the 5 interop boxes.
- **`lib/main.dart`** *(Modified)*
  - **Change**: Replaced the starter counter app with `PlatformInteropApp` and `PlatformInteropHomePage` rendering all 5 interactive cards on a single scrollable screen.
  - **Reason**: Presents all 5 platform interop mechanisms together with live native data and in-card action buttons.
- **`test/widget_test.dart`** *(Modified)*
  - **Change**: Added widget tests verifying all 5 cards, text inputs, stream toggling, and button actions, plus `TestDefaultBinaryMessengerBinding` wire tests for `MethodChannel`, `BasicMessageChannel`, and `BiometricApi`.
  - **Reason**: Ensures UI interactions and binary messenger channel contracts work reliably.
- **`README.md`** *(Modified)*
  - **Change**: Replaced the template README with project architecture, file-by-file change explanations, and setup/run commands.
  - **Reason**: Documents how every piece of the interop demo fits together.

---

## Running & Regenerating

```bash
# Install dependencies
flutter pub get

# (Optional) Regenerate Pigeon bindings
dart run pigeon --input pigeons/biometric_api.dart

# (Optional) Regenerate FFI bindings from C header
dart run ffigen --config ffigen.yaml

# Run static analysis and tests
flutter analyze
flutter test

# Run on Android device or emulator
flutter run
```
