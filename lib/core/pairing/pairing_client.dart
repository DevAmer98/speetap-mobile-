import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

class PairingPayload {
  const PairingPayload({
    required this.ip,
    required this.port,
    required this.token,
  });

  factory PairingPayload.fromQr(String raw) {
    final decoded = json.decode(raw) as Map<String, dynamic>;
    final port = decoded['port'];
    return PairingPayload(
      ip: decoded['ip'] as String,
      port: port is int ? port : (port as num).toInt(),
      token: decoded['token'] as String,
    );
  }

  final String ip;
  final int port;
  final String token;
}

class PairingResult {
  const PairingResult({required this.success, required this.message});

  final bool success;
  final String message;
}

class PairingClient {
  PairingClient({
    required this.payload,
    this.deviceName = 'Mobile',
  });

  final PairingPayload payload;
  final String deviceName;

  WebSocketChannel? _channel;

  Future<PairingResult> pair(String pin) async {
    await _connect();

    _channel!.sink.add(
      json.encode({
        'type': 'pair_request',
        'token': payload.token,
      }),
    );

    _channel!.sink.add(
      json.encode({
        'type': 'pair_verify',
        'token': payload.token,
        'pin': pin,
        'deviceName': deviceName,
      }),
    );

    return _waitForResult();
  }

  Future<void> dispose() async {
    await _channel?.sink.close();
  }

  Future<void> _connect() async {
    if (_channel != null) return;

    final uri = Uri(
      scheme: 'ws',
      host: payload.ip,
      port: payload.port,
    );

    _channel = WebSocketChannel.connect(uri);
  }

  Future<PairingResult> _waitForResult() {
    final completer = Completer<PairingResult>();
    late final StreamSubscription sub;

    sub = _channel!.stream.listen(
      (event) {
        try {
          final data = json.decode(event as String) as Map<String, dynamic>;
          final type = data['type'] as String?;
          final message = data['message'] as String? ?? '';

          if (type == 'pair_success') {
            completer.complete(PairingResult(success: true, message: message));
          } else if (type == 'pair_failed') {
            completer.complete(PairingResult(success: false, message: message));
          }
        } catch (_) {
          completer.complete(
            const PairingResult(success: false, message: 'Invalid response from desktop.'),
          );
        } finally {
          sub.cancel();
          dispose();
        }
      },
      onError: (err) {
        if (!completer.isCompleted) {
          completer.complete(
            PairingResult(success: false, message: 'Connection error: $err'),
          );
        }
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.complete(
            const PairingResult(success: false, message: 'Connection closed.'),
          );
        }
      },
    );

    return completer.future;
  }
}
