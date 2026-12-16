import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'services/platform_interop_service.dart';
import 'widgets/interop_card.dart';

void main() {
  runApp(const PlatformInteropApp());
}

/// Single-page Flutter app demonstrating all 5 platform interop mechanisms.
class PlatformInteropApp extends StatelessWidget {
  const PlatformInteropApp({super.key, this.service});

  final PlatformInteropGateway? service;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Platform Interop',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1E56A0)),
      ),
      home: PlatformInteropHomePage(
        service: service ?? PlatformInteropService(),
      ),
    );
  }
}

class PlatformInteropHomePage extends StatefulWidget {
  const PlatformInteropHomePage({super.key, required this.service});

  final PlatformInteropGateway service;

  @override
  State<PlatformInteropHomePage> createState() =>
      _PlatformInteropHomePageState();
}

class _PlatformInteropHomePageState extends State<PlatformInteropHomePage> {
  // 1. MethodChannel state
  String _batteryData = 'Tap button to fetch battery level';
  String? _batteryMeta;
  bool _batteryLoading = false;
  bool _batteryError = false;

  // 2. EventChannel state
  StreamSubscription<String>? _chargingSub;
  bool _isStreaming = false;
  String _chargingData = 'Waiting for EventChannel events...';
  String? _chargingMeta;
  bool _chargingError = false;

  // 3. BasicMessageChannel state
  final TextEditingController _chatController = TextEditingController(
    text: 'Hello Native!',
  );
  String _chatData = 'Tap "Send Message" to exchange strings with Native';
  String? _chatPushData;
  bool _chatLoading = false;
  bool _chatError = false;

  // 4. Pigeon state
  final TextEditingController _reasonController = TextEditingController(
    text: 'Unlock App',
  );
  String _pigeonData = 'Tap "Authenticate" to invoke type-safe BiometricApi';
  String? _pigeonMeta;
  bool _pigeonLoading = false;
  bool _pigeonError = false;

  // 5. FFIgen state
  final TextEditingController _ffiAController = TextEditingController(
    text: '5',
  );
  final TextEditingController _ffiBController = TextEditingController(
    text: '3',
  );
  String _ffiData = 'Tap "Compute Sync (FFI)" to call native C directly';
  String? _ffiMeta;
  bool _ffiError = false;

  @override
  void initState() {
    super.initState();
    _registerIncomingChatListener();
    _fetchBatteryLevel();
    _startChargingStream();
    _runFfiMath();
  }

  @override
  void dispose() {
    _chargingSub?.cancel();
    widget.service.setIncomingChatHandler(null);
    _chatController.dispose();
    _reasonController.dispose();
    _ffiAController.dispose();
    _ffiBController.dispose();
    super.dispose();
  }

  void _registerIncomingChatListener() {
    widget.service.setIncomingChatHandler((String? message) async {
      if (mounted && message != null) {
        setState(() {
          _chatPushData = message;
        });
      }
      return 'Dart received: $message';
    });
  }

  Future<void> _fetchBatteryLevel() async {
    setState(() {
      _batteryLoading = true;
      _batteryError = false;
    });
    try {
      final int level = await widget.service.getBatteryLevel();
      if (!mounted) return;
      setState(() {
        _batteryData = 'Battery Level: $level%';
        _batteryMeta = 'Fetched via invokeMethod("getBatteryLevel")';
        _batteryLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _batteryData = 'Error: $e';
        _batteryMeta = 'MethodChannel call failed on this platform';
        _batteryError = true;
        _batteryLoading = false;
      });
    }
  }

  void _toggleChargingStream() {
    if (_isStreaming) {
      _chargingSub?.cancel();
      _chargingSub = null;
      setState(() {
        _isStreaming = false;
        _chargingMeta = 'Stream paused by user';
      });
    } else {
      _startChargingStream();
    }
  }

  void _startChargingStream() {
    _chargingSub?.cancel();
    setState(() {
      _isStreaming = true;
      _chargingError = false;
      _chargingMeta = 'Listening to native EventChannel stream...';
    });

    _chargingSub = widget.service.chargingStream.listen(
      (String event) {
        if (!mounted) return;
        setState(() {
          _chargingData = event;
          _chargingMeta = 'Live stream active (Native -> Dart)';
          _chargingError = false;
        });
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _chargingData = 'Stream error: $error';
          _chargingMeta = 'EventChannel unavailable on this platform';
          _chargingError = true;
          _isStreaming = false;
        });
      },
      onDone: () {
        if (!mounted) return;
        setState(() {
          _isStreaming = false;
          _chargingMeta = 'Stream closed by native side';
        });
      },
    );
  }

  Future<void> _sendBasicMessage() async {
    final String text = _chatController.text.trim();
    final String payload = text.isEmpty ? 'Hello Native!' : text;
    setState(() {
      _chatLoading = true;
      _chatError = false;
    });
    try {
      final String reply = await widget.service.sendChatMessage(payload);
      if (!mounted) return;
      setState(() {
        _chatData = reply;
        _chatLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _chatData = 'Error: $e';
        _chatError = true;
        _chatLoading = false;
      });
    }
  }

  Future<void> _runPigeonAuth() async {
    final String reason = _reasonController.text.trim().isEmpty
        ? 'Unlock App'
        : _reasonController.text.trim();
    setState(() {
      _pigeonLoading = true;
      _pigeonError = false;
    });
    try {
      final bool isAuthenticated = await widget.service.authenticate(reason);
      if (!mounted) return;
      setState(() {
        _pigeonData = isAuthenticated
            ? 'Authenticated: true (Access Granted)'
            : 'Authenticated: false (Cancelled / Denied)';
        _pigeonMeta =
            'Returned from type-safe BiometricApi.authenticate("$reason")';
        _pigeonLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _pigeonData = 'Error: $e';
        _pigeonMeta = 'Pigeon HostApi call failed on this platform';
        _pigeonError = true;
        _pigeonLoading = false;
      });
    }
  }

  void _runFfiMath() {
    final int? a = int.tryParse(_ffiAController.text.trim());
    final int? b = int.tryParse(_ffiBController.text.trim());
    if (a == null || b == null) {
      setState(() {
        _ffiData = 'Please enter valid integers for A and B';
        _ffiMeta = null;
        _ffiError = true;
      });
      return;
    }
    try {
      final FfiMathResult result = widget.service.computeNativeMath(a, b);
      setState(() {
        _ffiData =
            'add(${result.a}, ${result.b}) = ${result.sum}   |   '
            'multiply(${result.a}, ${result.b}) = ${result.product}';
        _ffiMeta =
            'Synchronous C call via ${result.sourceLibrary} '
            '(${result.elapsedMicroseconds} us)';
        _ffiError = false;
      });
    } catch (e) {
      setState(() {
        _ffiData = 'FFI error: $e';
        _ffiMeta = 'libmath.so is built for Android NDK targets';
        _ffiError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Flutter Platform Interop'),
        backgroundColor: colorScheme.surfaceContainerLow,
        actions: [
          IconButton(
            key: const Key('btn_refresh_all'),
            tooltip: 'Refresh battery & FFI',
            onPressed: () {
              _fetchBatteryLevel();
              _runFfiMath();
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Text(
                  'Single-page demo of all 5 native bridges running live.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),

                // 1. MethodChannel Card
                InteropCard(
                  key: const Key('card_method_channel'),
                  stepNumber: 1,
                  title: 'MethodChannel',
                  subtitle: 'One-Time Request -> Response (e.g. battery level)',
                  sourceLabel: "Data from MethodChannel ('com.app/battery')",
                  modeBadge: 'Async • 1->1',
                  accentColor: const Color(0xFF1E56A0),
                  dataText: _batteryData,
                  secondaryDataText: _batteryMeta,
                  isError: _batteryError,
                  isLoading: _batteryLoading,
                  actionLabel: 'Get Battery Level',
                  actionIcon: Icons.battery_charging_full,
                  onAction: _fetchBatteryLevel,
                ),
                const SizedBox(height: 12),

                // 2. EventChannel Card
                InteropCard(
                  key: const Key('card_event_channel'),
                  stepNumber: 2,
                  title: 'EventChannel',
                  subtitle: 'Continuous Stream: Native -> Dart (charging status)',
                  sourceLabel:
                      "Data from EventChannel ('com.app/charging_status')",
                  modeBadge: _isStreaming ? 'Live Stream' : 'Paused',
                  accentColor: const Color(0xFF0E7C66),
                  dataText: _chargingData,
                  secondaryDataText: _chargingMeta,
                  isError: _chargingError,
                  actionLabel: _isStreaming ? 'Pause Stream' : 'Start Stream',
                  actionIcon: _isStreaming ? Icons.pause : Icons.play_arrow,
                  onAction: _toggleChargingStream,
                ),
                const SizedBox(height: 12),

                // 3. BasicMessageChannel Card
                InteropCard(
                  key: const Key('card_basic_message_channel'),
                  stepNumber: 3,
                  title: 'BasicMessageChannel',
                  subtitle: 'Bi-Directional Custom Messages (StringCodec)',
                  sourceLabel: "Data from BasicMessageChannel ('com.app/chat')",
                  modeBadge: 'Async • Bi-Dir',
                  accentColor: const Color(0xFF7B3FA0),
                  dataText: _chatData,
                  secondaryDataText: _chatPushData,
                  isError: _chatError,
                  isLoading: _chatLoading,
                  inputArea: TextField(
                    key: const Key('input_chat_message'),
                    controller: _chatController,
                    decoration: const InputDecoration(
                      labelText: 'Message to Native',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  actionLabel: 'Send Message',
                  actionIcon: Icons.send,
                  onAction: _sendBasicMessage,
                ),
                const SizedBox(height: 12),

                // 4. Pigeon Card
                InteropCard(
                  key: const Key('card_pigeon'),
                  stepNumber: 4,
                  title: 'Pigeon',
                  subtitle: 'Compile-Time Type-Safe Channel (BiometricApi)',
                  sourceLabel: 'Data from Pigeon HostApi (BiometricApi)',
                  modeBadge: 'Type-Safe',
                  accentColor: const Color(0xFFC25E00),
                  dataText: _pigeonData,
                  secondaryDataText: _pigeonMeta,
                  isError: _pigeonError,
                  isLoading: _pigeonLoading,
                  inputArea: TextField(
                    key: const Key('input_biometric_reason'),
                    controller: _reasonController,
                    decoration: const InputDecoration(
                      labelText: 'Authentication Reason',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  actionLabel: 'Authenticate',
                  actionIcon: Icons.fingerprint,
                  onAction: _runPigeonAuth,
                ),
                const SizedBox(height: 12),

                // 5. FFIgen Card
                InteropCard(
                  key: const Key('card_ffi'),
                  stepNumber: 5,
                  title: 'FFIgen / Native C',
                  subtitle:
                      'Direct Synchronous Native Calls (zero serialization)',
                  sourceLabel: 'Data from FFIgen (libmath.so -> add/multiply)',
                  modeBadge: 'Sync • Fastest',
                  accentColor: const Color(0xFFB3261E),
                  dataText: _ffiData,
                  secondaryDataText: _ffiMeta,
                  isError: _ffiError,
                  inputArea: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('input_ffi_a'),
                          controller: _ffiAController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Input A',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          key: const Key('input_ffi_b'),
                          controller: _ffiBController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Input B',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  actionLabel: 'Compute Sync (FFI)',
                  actionIcon: Icons.bolt,
                  onAction: _runFfiMath,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
