import 'package:flutter/cupertino.dart';

import '../presentation/screens/splash/splash_screen.dart';
import '../presentation/screens/connect/connect_screen.dart';
import '../presentation/screens/pairing/qr_pairing_screen.dart';
import '../presentation/screens/deck/deck_screen.dart';

class AppRouter {
  static Route onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case '/':
        return _cupertino(const SplashScreen());

      case '/connect':
        return _cupertino(const ConnectScreen());

      case '/pair-qr':
        return _cupertino(const QRPairingScreen());

      case '/deck':
        return _cupertino(const DeckScreen());

      default:
        return _cupertino(const SplashScreen());
    }
  }

  /// Cupertino-style push transition
  static Route _cupertino(Widget page) {
    return CupertinoPageRoute(builder: (_) => page);
  }

  /// Navigation Helpers -------------------------------------

  static void toConnect(BuildContext context) {
    Navigator.pushReplacementNamed(context, '/connect');
  }

  static void toQRPairing(BuildContext context) {
    Navigator.push(
      context,
      CupertinoPageRoute(builder: (_) => const QRPairingScreen()),
    );
  }

  static void toDeck(BuildContext context) {
    Navigator.pushReplacementNamed(context, '/deck');
  }
}
