import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import 'package:speetab/core/pairing/pairing_client.dart';

class DeckSlotUpdate {
  const DeckSlotUpdate({
    required this.label,
    required this.name,
    required this.path,
    required this.icon,
  });

  final String label;
  final String? name;
  final String? path;
  final String? icon;

  Map<String, dynamic> toJson() => {
        'label': label,
        'name': name,
        'path': path,
        'icon': icon,
      };

  factory DeckSlotUpdate.fromJson(Map<String, dynamic> map) {
    final label = (map['label'] as String?) ?? 'Slot';
    final name = map['name'] as String? ?? map['payload'] as String?;
    final path = map['path'] as String?;
    final icon = map['icon'] as String?;
    return DeckSlotUpdate(label: label, name: name, path: path, icon: icon);
  }
}

class DeckProfileUpdate {
  const DeckProfileUpdate({
    required this.id,
    required this.name,
    required this.slots,
  });

  final String id;
  final String name;
  final List<DeckSlotUpdate> slots;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'slots': slots.map((s) => s.toJson()).toList(),
      };

  factory DeckProfileUpdate.fromJson(Map<String, dynamic> map, int index) {
    final id = (map['id'] as String?) ?? (map['profileId'] as String?) ?? 'profile-${index + 1}';
    final name = (map['name'] as String?) ?? 'Profile ${index + 1}';
    final slotsRaw = map['slots'] as List<dynamic>? ?? [];
    final slots = slotsRaw
        .map((item) => DeckSlotUpdate.fromJson((item as Map<String, dynamic>? ?? <String, dynamic>{})))
        .toList();
    return DeckProfileUpdate(id: id, name: name, slots: slots);
  }
}

class DeckSyncState {
  const DeckSyncState({
    required this.slots,
    required this.activeProfileId,
    required this.activeProfileName,
    required this.profiles,
  });

  final List<DeckSlotUpdate> slots;
  final String? activeProfileId;
  final String? activeProfileName;
  final List<DeckProfileUpdate> profiles;

  List<DeckSlotUpdate> get activeSlots {
    final match = profiles.where((p) => p.id == activeProfileId);
    if (match.isNotEmpty) return match.first.slots;
    if (profiles.isNotEmpty) return profiles.first.slots;
    return slots;
  }

  Map<String, dynamic> toJson() => {
        'slots': slots.map((s) => s.toJson()).toList(),
        'activeProfileId': activeProfileId,
        'activeProfileName': activeProfileName,
        'profiles': profiles.map((p) => p.toJson()).toList(),
      };

  factory DeckSyncState.fromJson(Map<String, dynamic> data) {
    final slotsRaw = data['slots'] as List<dynamic>? ?? [];
    final slots = slotsRaw
        .map((item) => DeckSlotUpdate.fromJson((item as Map<String, dynamic>? ?? <String, dynamic>{})))
        .toList();

    final profilesRaw = data['profiles'] as List<dynamic>? ?? [];
    final profiles = profilesRaw
        .asMap()
        .entries
        .map((entry) =>
            DeckProfileUpdate.fromJson((entry.value as Map<String, dynamic>? ?? <String, dynamic>{}), entry.key))
        .toList();

    return DeckSyncState(
      slots: slots,
      activeProfileId: (data['activeProfileId'] as String?) ?? (data['profileId'] as String?),
      activeProfileName: (data['activeProfileName'] as String?) ?? (data['profileName'] as String?),
      profiles: profiles,
    );
  }
}

class DeckSyncClient {
  DeckSyncClient({required this.payload});

  final PairingPayload payload;

  WebSocketChannel? _channel;
  StreamSubscription? _sub;
  final StreamController<DeckSyncState> _controller =
      StreamController<DeckSyncState>.broadcast();

  Stream<DeckSyncState> get stream => _controller.stream;

  Future<void> connect() async {
    if (_channel != null) return;

    final uri = Uri(scheme: 'ws', host: payload.ip, port: payload.port);
    _channel = WebSocketChannel.connect(uri);

    _sub = _channel!.stream.listen(
      _handleMessage,
      onError: (err) => _controller.addError(err),
      onDone: () => _controller.addError('Connection closed'),
    );

    _channel!.sink.add(
      json.encode({
        'type': 'deck_subscribe',
        'token': payload.token,
      }),
    );
  }

  void requestSync() {
    if (_channel == null) return;
    _channel!.sink.add(
      json.encode({
        'type': 'deck_sync_request',
        'token': payload.token,
      }),
    );
  }

  void dispose() {
    _sub?.cancel();
    _channel?.sink.close();
    _controller.close();
  }

  void _handleMessage(dynamic raw) {
    try {
      final data = json.decode(raw as String) as Map<String, dynamic>;
      final type = data['type'] as String?;
      if (type != 'deck_update') return;

      _controller.add(DeckSyncState.fromJson(data));
    } catch (_) {
      _controller.addError('Invalid deck update received.');
    }
  }

  void openSlot(String label, {String? profileId}) {
    if (_channel == null) return;
    final message = <String, dynamic>{
      'type': 'deck_open',
      'label': label,
      'token': payload.token,
    };
    if (profileId != null) {
      message['profileId'] = profileId;
    }
    _channel!.sink.add(json.encode(message));
  }
}
