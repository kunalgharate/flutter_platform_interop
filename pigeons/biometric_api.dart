import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/pigeon/biometric_api.g.dart',
    kotlinOut:
        'android/app/src/main/kotlin/com/example/flutter_platform_interop/BiometricApi.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'com.example.flutter_platform_interop',
    ),
    swiftOut: 'ios/Runner/BiometricApi.g.swift',
  ),
)
@HostApi()
abstract class BiometricApi {
  @async
  bool authenticate(String reason);
}
