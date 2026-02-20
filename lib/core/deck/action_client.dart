import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import 'package:speetab/core/pairing/pairing_session.dart';

class ActionResult {
  const ActionResult({required this.success, required this.message});

  final bool success;
  final String message;
}

class ActionClient {
  Future<ActionResult> sendAction(String actionId) async {
    final payload = PairingSession.instance.payload;
    if (payload == null) {
      return const ActionResult(
        success: false,
        message: 'No pairing session found. Please re-pair.',
      );
    }

    final channel = WebSocketChannel.connect(
      Uri(scheme: 'ws', host: payload.ip, port: payload.port),
    );

    final completer = Completer<ActionResult>();
    late final StreamSubscription sub;

    sub = channel.stream.listen(
      (event) {
        try {
          final data = json.decode(event as String) as Map<String, dynamic>;
          final type = data['type'] as String?;
          final message = data['message'] as String? ?? '';
          if (type == 'action_ack' && data['actionId'] == actionId) {
            completer.complete(ActionResult(success: true, message: message));
          } else if (type == 'action_error' && data['actionId'] == actionId) {
            completer.complete(ActionResult(success: false, message: message));
          }
        } catch (_) {
          completer.complete(
            const ActionResult(success: false, message: 'Invalid response from desktop.'),
          );
        } finally {
          sub.cancel();
          channel.sink.close();
        }
      },
      onError: (err) {
        if (!completer.isCompleted) {
          completer.complete(
            ActionResult(success: false, message: 'Connection error: $err'),
          );
        }
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.complete(
            const ActionResult(success: false, message: 'Connection closed.'),
          );
        }
      },
    );

    channel.sink.add(
      json.encode({
        'type': 'action',
        'actionId': actionId,
        'token': payload.token,
      }),
    );

    return completer.future;
  }
}
