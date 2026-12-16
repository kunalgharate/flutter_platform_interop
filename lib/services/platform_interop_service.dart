import 'dart:ffi';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

import '../ffi/native_math_bindings.g.dart';
import '../pigeon/biometric_api.g.dart';

/// Result returned from synchronous native C math calls via FFIgen bindings.
class FfiMathResult {
  const FfiMathResult({
    required this.a,
    required this.b,
    required this.sum,
    required this.product,
    required this.elapsedMicroseconds,
    required this.sourceLibrary,
  });

  final int a;
  final int b;
  final int sum;
  final int product;
  final int elapsedMicroseconds;
  final String sourceLibrary;
}

/// Abstract interface for the 5 Flutter platform interop mechanisms.
abstract class PlatformInteropGateway {
  /// 1. MethodChannel: One-time async request -> response.
  Future<int> getBatteryLevel();

  /// 2. EventChannel: Continuous native -> Dart stream.
  Stream<String> get chargingStream;

  /// 3. BasicMessageChannel: Bi-directional string messaging.
  Future<String> sendChatMessage(String message);

  /// Registers a listener for native-initiated BasicMessageChannel messages.
  void setIncomingChatHandler(Future<String> Function(String? message)? handler);

  /// 4. Pigeon: Compile-time type-safe HostApi call.
  Future<bool> authenticate(String reason);

  /// 5. FFIgen: Direct synchronous C call with zero serialization overhead.
  FfiMathResult computeNativeMath(int a, int b);
}

/// Production implementation backed by Android/native channels, Pigeon, and FFI.
class PlatformInteropService implements PlatformInteropGateway {
  PlatformInteropService({
    MethodChannel? batteryChannel,
    EventChannel? chargingEventChannel,
    BasicMessageChannel<String>? chatChannel,
    BiometricApi? biometricApi,
    this.mathBindings,
  }) : _batteryChannel = batteryChannel ?? const MethodChannel('com.app/battery'),
       _chargingEventChannel =
           chargingEventChannel ?? const EventChannel('com.app/charging_status'),
       _chatChannel =
           chatChannel ??
           const BasicMessageChannel<String>('com.app/chat', StringCodec()),
       _biometricApi = biometricApi ?? BiometricApi();

  final MethodChannel _batteryChannel;
  final EventChannel _chargingEventChannel;
  final BasicMessageChannel<String> _chatChannel;
  final BiometricApi _biometricApi;
  NativeMathBindings? mathBindings;

  @override
  Future<int> getBatteryLevel() async {
    final int? level = await _batteryChannel.invokeMethod<int>('getBatteryLevel');
    if (level == null) {
      throw PlatformException(
        code: 'NULL_BATTERY',
        message: 'Native side returned null battery level.',
      );
    }
    return level;
  }

  @override
  Stream<String> get chargingStream {
    return _chargingEventChannel
        .receiveBroadcastStream()
        .map((dynamic event) => event.toString());
  }

  @override
  Future<String> sendChatMessage(String message) async {
    final String? reply = await _chatChannel.send(message);
    return reply ?? '(empty reply from native)';
  }

  @override
  void setIncomingChatHandler(
    Future<String> Function(String? message)? handler,
  ) {
    _chatChannel.setMessageHandler(handler);
  }

  @override
  Future<bool> authenticate(String reason) {
    return _biometricApi.authenticate(reason);
  }

  @override
  FfiMathResult computeNativeMath(int a, int b) {
    final bindings = _resolveMathBindings();
    final stopwatch = Stopwatch()..start();
    final sum = bindings.add(a, b);
    final product = bindings.multiply(a, b);
    stopwatch.stop();

    return FfiMathResult(
      a: a,
      b: b,
      sum: sum,
      product: product,
      elapsedMicroseconds: stopwatch.elapsedMicroseconds,
      sourceLibrary: Platform.isAndroid ? 'libmath.so (JNI/NDK C)' : 'process()',
    );
  }

  NativeMathBindings _resolveMathBindings() {
    if (mathBindings != null) {
      return mathBindings!;
    }
    final DynamicLibrary library = Platform.isAndroid
        ? DynamicLibrary.open('libmath.so')
        : DynamicLibrary.process();
    mathBindings = NativeMathBindings(library);
    return mathBindings!;
  }
}
