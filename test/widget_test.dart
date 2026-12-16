import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_platform_interop/main.dart';
import 'package:flutter_platform_interop/pigeon/biometric_api.g.dart';
import 'package:flutter_platform_interop/services/platform_interop_service.dart';

class FakePlatformInteropGateway implements PlatformInteropGateway {
  int batteryLevel = 84;
  final StreamController<String> chargingController =
      StreamController<String>.broadcast();
  bool authResult = true;
  Future<String> Function(String? message)? incomingHandler;

  String? lastChatSent;
  String? lastAuthReason;

  @override
  Future<int> getBatteryLevel() async => batteryLevel;

  @override
  Stream<String> get chargingStream => chargingController.stream;

  @override
  Future<String> sendChatMessage(String message) async {
    lastChatSent = message;
    return 'Native ACK: "$message"';
  }

  @override
  void setIncomingChatHandler(
    Future<String> Function(String? message)? handler,
  ) {
    incomingHandler = handler;
  }

  @override
  Future<bool> authenticate(String reason) async {
    lastAuthReason = reason;
    return authResult;
  }

  @override
  FfiMathResult computeNativeMath(int a, int b) {
    return FfiMathResult(
      a: a,
      b: b,
      sum: a + b,
      product: a * b,
      elapsedMicroseconds: 2,
      sourceLibrary: 'libmath.so (test)',
    );
  }

  Future<void> dispose() async {
    await chargingController.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('renders all 5 interop cards and updates data via card buttons', (
    WidgetTester tester,
  ) async {
    final fake = FakePlatformInteropGateway();
    addTearDown(fake.dispose);

    await tester.pumpWidget(PlatformInteropApp(service: fake));
    await tester.pumpAndSettle();

    // Verify all 5 cards exist on the single page (scroll through ListView)
    expect(find.byKey(const Key('card_method_channel')), findsOneWidget);
    expect(find.byKey(const Key('card_event_channel')), findsOneWidget);
    expect(find.text('Battery Level: 84%'), findsOneWidget);

    // 1. MethodChannel button refresh
    fake.batteryLevel = 92;
    await tester.tap(find.text('Get Battery Level'));
    await tester.pumpAndSettle();
    expect(find.text('Battery Level: 92%'), findsOneWidget);

    // 2. EventChannel live stream & Pause/Start toggle
    fake.chargingController.add('Charging (AC) • 92% • #1');
    await tester.pumpAndSettle();
    expect(find.text('Charging (AC) • 92% • #1'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pause Stream'));
    await tester.pumpAndSettle();
    expect(find.text('Start Stream'), findsOneWidget);

    // 3. BasicMessageChannel send + native push
    await tester.drag(find.byType(ListView), const Offset(0, -250));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('input_chat_message')),
      'Ping Native',
    );
    await tester.ensureVisible(find.text('Send Message'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send Message'));
    await tester.pumpAndSettle();
    expect(fake.lastChatSent, 'Ping Native');
    expect(find.text('Native ACK: "Ping Native"'), findsOneWidget);

    await fake.incomingHandler?.call('Native Push -> Dart: Pong!');
    await tester.pumpAndSettle();
    expect(find.text('Native Push -> Dart: Pong!'), findsOneWidget);

    // 4. Pigeon BiometricApi card
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Authenticate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Authenticate'));
    await tester.pumpAndSettle();
    expect(fake.lastAuthReason, 'Unlock App');
    expect(find.text('Authenticated: true (Access Granted)'), findsOneWidget);

    // 5. FFIgen card
    await tester.drag(find.byType(ListView), const Offset(0, -350));
    await tester.pumpAndSettle();
    expect(
      find.text('add(5, 3) = 8   |   multiply(5, 3) = 15'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('input_ffi_a')), '7');
    await tester.enterText(find.byKey(const Key('input_ffi_b')), '6');
    await tester.ensureVisible(find.text('Compute Sync (FFI)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compute Sync (FFI)'));
    await tester.pumpAndSettle();
    expect(
      find.text('add(7, 6) = 13   |   multiply(7, 6) = 42'),
      findsOneWidget,
    );
  });

  test('PlatformInteropService wires MethodChannel, BasicMessageChannel, and Pigeon', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    messenger.setMockMethodCallHandler(
      const MethodChannel('com.app/battery'),
      (MethodCall call) async {
        if (call.method == 'getBatteryLevel') {
          return 77;
        }
        return null;
      },
    );

    const chatChannel = BasicMessageChannel<String>(
      'com.app/chat',
      StringCodec(),
    );
    messenger.setMockMessageHandler('com.app/chat', (ByteData? message) async {
      final decoded = const StringCodec().decodeMessage(message);
      return const StringCodec().encodeMessage('Reply: $decoded');
    });

    const pigeonChannelName =
        'dev.flutter.pigeon.flutter_platform_interop.BiometricApi.authenticate';
    messenger.setMockMessageHandler(pigeonChannelName, (ByteData? message) async {
      final decoded =
          BiometricApi.pigeonChannelCodec.decodeMessage(message) as List<Object?>;
      final reason = decoded[0] as String;
      return BiometricApi.pigeonChannelCodec.encodeMessage(<Object?>[
        reason == 'Unlock App',
      ]);
    });

    addTearDown(() {
      messenger.setMockMethodCallHandler(
        const MethodChannel('com.app/battery'),
        null,
      );
      messenger.setMockMessageHandler('com.app/chat', null);
      messenger.setMockMessageHandler(pigeonChannelName, null);
    });

    final service = PlatformInteropService(chatChannel: chatChannel);
    expect(await service.getBatteryLevel(), 77);
    expect(await service.sendChatMessage('Hi'), 'Reply: Hi');
    expect(await service.authenticate('Unlock App'), isTrue);
    expect(await service.authenticate('Deny'), isFalse);
  });
}
