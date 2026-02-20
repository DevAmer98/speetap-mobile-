import 'package:speetab/core/pairing/pairing_client.dart';

class PairingSession {
  PairingSession._();

  static final PairingSession instance = PairingSession._();

  PairingPayload? _payload;

  PairingPayload? get payload => _payload;

  void save(PairingPayload payload) {
    _payload = payload;
  }
}
