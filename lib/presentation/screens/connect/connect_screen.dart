import 'package:flutter/material.dart';
import 'package:network_info_plus/network_info_plus.dart';

import 'package:speetab/core/theme/app_colors.dart';
import 'package:speetab/core/theme/app_text_styles.dart';
import 'package:speetab/routing/app_router.dart';

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key});

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  String? _ssid;
  bool _loadingSsid = false;

  static const List<_ConnectStep> _steps = [
    _ConnectStep(
      icon: Icons.devices_other_rounded,
      title: 'Prepare SpeeTap',
      description: 'Power on the deck and open the desktop companion app so it starts broadcasting.',
      accent: AppColors.primary,
    ),
    _ConnectStep(
      icon: Icons.wifi_tethering_rounded,
      title: 'Join the network',
      description: 'Keep both devices on the same secure Wi-Fi network for a stable link.',
      accent: AppColors.secondary,
    ),
    _ConnectStep(
      icon: Icons.grid_view_rounded,
      title: 'Confirm pairing',
      description: 'Match the on-screen code to finish the handshake and sync your layouts.',
      accent: AppColors.highlight,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadSsid();
  }

  Future<void> _loadSsid() async {
    setState(() {
      _loadingSsid = true;
    });
    try {
      final info = NetworkInfo();
      final wifiName = await info.getWifiName();
      if (!mounted) return;
      setState(() {
        _ssid = _formatSsid(wifiName);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _ssid = null;
      });
    } finally {
      if (mounted) {
        setState(() {
          _loadingSsid = false;
        });
      }
    }
  }

  String _formatSsid(String? raw) {
    final trimmed = raw?.replaceAll('"', '').trim();
    if (trimmed == null || trimmed.isEmpty || trimmed.toLowerCase() == 'null') {
      return 'Wi-Fi not detected';
    }
    return trimmed;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF131A2E), AppColors.background],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Header(),
                      const SizedBox(height: 28),
                      _StatusWrap(
                        ssid: _ssid,
                        loadingSsid: _loadingSsid,
                      ),
                      const SizedBox(height: 24),
                      Column(
                        children: [
                          for (int i = 0; i < _steps.length; i++) ...[
                            _StepTile(step: _steps[i]),
                            if (i != _steps.length - 1) const SizedBox(height: 16),
                          ],
                        ],
                      ),
                      const SizedBox(height: 32),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () => AppRouter.toQRPairing(context),
                          child: const Text('Find my SpeeTap'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () => AppRouter.toDeck(context),
                          child: const Text('Open deck controls'),
                        ),
                      ),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: AppColors.stroke),
        gradient: const LinearGradient(
          colors: [Color(0xFF1F2540), Color(0xFF151A29)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 32,
            offset: Offset(0, 18),
            spreadRadius: -10,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Image.asset(
            'assets/Artboard 1.png',
            width: 110,
            height: 110,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 20),
          Text('Connect SpeeTap', style: AppTextStyles.hero),
          const SizedBox(height: 8),
          Text(
            'Bring your wireless control deck online and keep every shortcut within reach.',
            style: AppTextStyles.body,
          ),
        ],
      ),
    );
  }
}

class _StatusWrap extends StatelessWidget {
  const _StatusWrap({required this.ssid, required this.loadingSsid});

  final String? ssid;
  final bool loadingSsid;

  @override
  Widget build(BuildContext context) {
    final statuses = [
      _Status(
        label: 'Wi-Fi',
        value: loadingSsid ? 'Checking…' : (ssid ?? 'Wi-Fi not detected'),
        color: AppColors.secondary,
        icon: Icons.wifi_rounded,
      ),
      const _Status(
        label: 'Deck',
        value: 'Waiting',
        color: AppColors.primary,
        icon: Icons.podcasts,
      ),
    ];

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: statuses
          .map(
            (status) => _StatusPill(
              icon: status.icon,
              label: status.label,
              value: status.value,
              color: status.color,
            ),
          )
          .toList(),
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({required this.step});

  final _ConnectStep step;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.stroke),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 24,
            offset: Offset(0, 18),
            spreadRadius: -12,
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [step.accent ?? AppColors.primary, step.accentDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Icon(step.icon, color: Colors.white, size: 30),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(step.title, style: AppTextStyles.title.copyWith(fontSize: 22)),
                const SizedBox(height: 6),
                Text(step.description, style: AppTextStyles.body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: AppColors.surfaceMuted,
        border: Border.all(color: AppColors.stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Text(label, style: AppTextStyles.subtitle.copyWith(fontSize: 14)),
          const SizedBox(width: 6),
          Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(color: AppColors.stroke, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: AppTextStyles.subtitle.copyWith(color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _ConnectStep {
  const _ConnectStep({
    required this.icon,
    required this.title,
    required this.description,
    this.accent,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color? accent;

  Color get accentDark => (accent ?? AppColors.primaryAccent).withValues(alpha: 0.7);
}

class _Status {
  const _Status({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;
}
