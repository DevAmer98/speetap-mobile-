import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:speetab/core/deck/deck_sync_client.dart';
import 'package:speetab/core/pairing/pairing_session.dart';
import 'package:speetab/core/theme/app_colors.dart';
import 'package:speetab/core/theme/app_text_styles.dart';
import 'package:speetab/core/utils/local_image.dart';
import 'package:speetab/routing/app_router.dart';

const List<Color> _slotPalette = [
  AppColors.primary,
  AppColors.secondary,
  AppColors.highlight,
  Color(0xFFF79AC0),
  AppColors.primaryAccent,
  Color(0xFF8CE7C0),
];

class DeckScreen extends StatefulWidget {
  const DeckScreen({super.key});

  @override
  State<DeckScreen> createState() => _DeckScreenState();
}

class _DeckScreenState extends State<DeckScreen> {
  static const String _deckCacheKey = 'deck_cache_v1';

  late List<_DeckProfile> _profiles;
  String? _activeProfileId;
  String? _expandedProfileId;
  DeckSyncClient? _syncClient;
  StreamSubscription<DeckSyncState>? _syncSub;
  bool _refreshing = false;
  String? _statusMessage;
  bool _statusSuccess = true;

  @override
  void initState() {
    super.initState();
    final seededSlots = _seedSlots();
    _profiles = [
      _DeckProfile(id: 'profile-1', name: 'Profile 1', slots: seededSlots),
    ];
    _activeProfileId = _profiles.first.id;
    _expandedProfileId = _activeProfileId;
    _restoreCachedState();
    _startSync();
  }

  List<_DeckSlot> _seedSlots() {
    return List<_DeckSlot>.generate(
      6,
      (idx) => _DeckSlot(
        label: 'Slot ${idx + 1}',
        appName: null,
        hue: _slotPalette[idx % _slotPalette.length],
      ),
    );
  }

  Future<void> _refreshFromDesktop() async {
    if (_syncClient != null) {
      setState(() {
        _refreshing = true;
        _statusMessage = null;
      });
      _syncClient!.requestSync();
    } else {
      setState(() {
        _statusMessage = 'Not paired. Pair to sync the deck.';
        _statusSuccess = false;
      });
    }
  }

  Future<void> _startSync() async {
    final payload = PairingSession.instance.payload;
    if (payload == null) return;

    _syncSub?.cancel();
    _syncClient?.dispose();

    final client = DeckSyncClient(payload: payload);
    setState(() {
      _syncClient = client;
      _refreshing = true;
      _statusMessage = null;
    });

    _syncSub = client.stream.listen(
      (state) {
        if (!mounted) return;
        final profiles = _mapProfilesFromState(state);
        final activeId = state.activeProfileId ?? _activeProfileId ?? profiles.first.id;
        final activeProfile =
            profiles.firstWhere((p) => p.id == activeId, orElse: () => profiles.first);
        final expandedId = _expandedProfileId;
        final resolvedExpandedId = profiles.any((p) => p.id == expandedId)
            ? expandedId
            : activeProfile.id;

        setState(() {
          _profiles = profiles;
          _activeProfileId = activeProfile.id;
          _expandedProfileId = resolvedExpandedId;
          _refreshing = false;
          _statusMessage = 'Live deck synced.';
          _statusSuccess = true;
        });
        _cacheState(state);
      },
      onError: (err) {
        if (!mounted) return;
        setState(() {
          _refreshing = false;
          _statusMessage = 'Sync error: $err';
          _statusSuccess = false;
        });
      },
    );

    await client.connect();
    client.requestSync();
  }

  @override
  void dispose() {
    _syncSub?.cancel();
    _syncClient?.dispose();
    super.dispose();
  }

  List<_DeckSlot> _mapToSlots(List<DeckSlotUpdate> updates) {
    final slots = _seedSlots();
    for (int i = 0; i < slots.length; i++) {
      if (i >= updates.length) break;
      slots[i] = slots[i].copyWith(appName: updates[i].name, icon: updates[i].icon);
    }
    return slots;
  }

  List<_DeckProfile> _mapProfilesFromState(DeckSyncState state) {
    if (state.profiles.isNotEmpty) {
      return state.profiles
          .map(
            (profile) => _DeckProfile(
              id: profile.id,
              name: profile.name,
              slots: _mapToSlots(profile.slots),
            ),
          )
          .toList();
    }

    return [
      _DeckProfile(
        id: state.activeProfileId ?? 'profile-1',
        name: state.activeProfileName ?? 'Profile 1',
        slots: _mapToSlots(state.slots),
      ),
    ];
  }

  Future<void> _restoreCachedState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_deckCacheKey);
      if (raw == null) return;
      final map = json.decode(raw) as Map<String, dynamic>;
      final state = DeckSyncState.fromJson(map);
      final profiles = _mapProfilesFromState(state);
      final activeId = state.activeProfileId ?? _activeProfileId ?? profiles.first.id;
      final activeProfile =
          profiles.firstWhere((p) => p.id == activeId, orElse: () => profiles.first);
      if (!mounted) return;
      setState(() {
        _profiles = profiles;
        _activeProfileId = activeProfile.id;
        _expandedProfileId = activeProfile.id;
        _statusMessage = 'Showing cached deck.';
        _statusSuccess = true;
      });
    } catch (_) {
      // Ignore cache errors silently.
    }
  }

  Future<void> _cacheState(DeckSyncState state) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_deckCacheKey, json.encode(state.toJson()));
    } catch (_) {
      // Ignore cache errors silently.
    }
  }

  void _handleTap(_DeckSlot slot) {
    _syncClient?.openSlot(slot.label, profileId: _activeProfileId);
    final msg = slot.appName ?? 'Empty slot';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${slot.label}: $msg'),
          duration: const Duration(milliseconds: 900),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final paired = PairingSession.instance.payload != null;
    final media = MediaQuery.of(context);
    final isLandscape = media.orientation == Orientation.landscape || media.size.width > media.size.height;
    final hPad = isLandscape ? 18.0 : 20.0;
    final vPad = isLandscape ? 6.0 : 14.0;
    final heroSize = isLandscape ? 18.0 : 28.0;
    final subtitleSize = isLandscape ? 10.0 : 14.0;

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
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isLandscape)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconButton(
                        onPressed: () => AppRouter.toConnect(context),
                        icon: const Icon(Icons.arrow_back_ios_new_rounded),
                        iconSize: 16,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Tap Sync',
                                    style: AppTextStyles.hero.copyWith(fontSize: heroSize),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              paired
                                  ? 'Tap a profile folder to expand its icons.'
                                  : 'Pair first to start mirroring your desktop deck.',
                              style: AppTextStyles.subtitle.copyWith(fontSize: subtitleSize),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (!paired)
                        OutlinedButton(
                          onPressed: () => AppRouter.toQRPairing(context),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Pair now'),
                        ),
                    ],
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            onPressed: () => AppRouter.toConnect(context),
                            icon: const Icon(Icons.arrow_back_ios_new_rounded),
                            iconSize: 20,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Tap Sync',
                                    style: AppTextStyles.hero.copyWith(fontSize: heroSize),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!paired) ...[
                            const SizedBox(width: 6),
                            OutlinedButton(
                              onPressed: () => AppRouter.toQRPairing(context),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text('Pair now'),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        paired
                            ? 'Tap a profile folder to expand its icons.'
                            : 'Pair first to start mirroring your desktop deck.',
                        style: AppTextStyles.subtitle.copyWith(fontSize: subtitleSize),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                SizedBox(height: isLandscape ? 6 : 12),
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.symmetric(horizontal: isLandscape ? 10 : 6, vertical: 6),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final profile = _profiles[index];
                              final expanded = profile.id == _expandedProfileId;
                              return Padding(
                                padding: EdgeInsets.only(bottom: isLandscape ? 8 : 12),
                                child: _ProfileBoxCard(
                                  profile: profile,
                                  expanded: expanded,
                                  paired: paired,
                                  isLandscape: isLandscape,
                                  onToggle: () {
                                    setState(() {
                                      if (_expandedProfileId == profile.id) {
                                        _expandedProfileId = null;
                                      } else {
                                        _expandedProfileId = profile.id;
                                        _activeProfileId = profile.id;
                                      }
                                    });
                                  },
                                  onSlotTap: _handleTap,
                                ),
                              );
                            },
                            childCount: _profiles.length,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(top: isLandscape ? 8 : 12),
                  child: _DeckStatusRow(
                    paired: paired,
                    refreshing: _refreshing,
                    onRefresh: _refreshFromDesktop,
                    onPair: () => AppRouter.toQRPairing(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DeckProfile {
  const _DeckProfile({
    required this.id,
    required this.name,
    required this.slots,
  });

  final String id;
  final String name;
  final List<_DeckSlot> slots;
}

class _ProfileBoxCard extends StatelessWidget {
  const _ProfileBoxCard({
    required this.profile,
    required this.expanded,
    required this.paired,
    required this.isLandscape,
    required this.onToggle,
    required this.onSlotTap,
  });

  final _DeckProfile profile;
  final bool expanded;
  final bool paired;
  final bool isLandscape;
  final VoidCallback onToggle;
  final ValueChanged<_DeckSlot> onSlotTap;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final accent = profile.slots.isNotEmpty ? profile.slots.first.hue : AppColors.primary;
    final headerPadding = EdgeInsets.symmetric(
      horizontal: isLandscape ? 10 : 16,
      vertical: isLandscape ? 10 : 14,
    );
    final titleStyle = AppTextStyles.title.copyWith(fontSize: isLandscape ? 12.5 : 15);
    final subtitleStyle = AppTextStyles.subtitle.copyWith(
      fontSize: isLandscape ? 9 : 11,
      color: Colors.white70,
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            colors: [
              AppColors.surfaceMuted.withValues(alpha: 0.96),
              AppColors.surface.withValues(alpha: 0.82),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 18,
              offset: const Offset(0, 12),
              spreadRadius: -12,
            ),
          ],
        ),
        child: Column(
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onToggle,
                child: Padding(
                  padding: headerPadding,
                  child: Row(
                    children: [
                      Container(
                        width: isLandscape ? 36 : 46,
                        height: isLandscape ? 36 : 46,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              accent.withValues(alpha: 0.9),
                              accent.withValues(alpha: 0.35),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.35),
                              blurRadius: 12,
                              spreadRadius: -4,
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          profile.name.characters.first.toUpperCase(),
                          style: AppTextStyles.title.copyWith(
                            fontSize: isLandscape ? 14 : 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(profile.name, style: titleStyle),
                            const SizedBox(height: 4),
                            Text('${profile.slots.length} apps', style: subtitleStyle),
                          ],
                        ),
                      ),
                      AnimatedRotation(
                        turns: expanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeInOut,
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: Colors.white.withValues(alpha: 0.75),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeInOut,
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: expanded ? const BoxConstraints() : const BoxConstraints(maxHeight: 0),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: expanded ? 1 : 0,
                  child: Padding(
                        padding: EdgeInsets.fromLTRB(
                      isLandscape ? 10 : 16,
                      0,
                      isLandscape ? 10 : 16,
                      isLandscape ? 12 : 16,
                    ),
                    child: Column(
                      children: [
                        Container(
                          height: 1,
                          margin: const EdgeInsets.only(bottom: 12),
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: isLandscape ? profile.slots.length : 3,
                            mainAxisSpacing: isLandscape ? 8 : 12,
                            crossAxisSpacing: isLandscape ? 8 : 12,
                            childAspectRatio: isLandscape ? 1.05 : 0.92,
                          ),
                          itemCount: profile.slots.length,
                          itemBuilder: (context, index) {
                            final slot = profile.slots[index];
                            return _ProfileAppTile(
                              slot: slot,
                              disabled: !paired,
                              isLandscape: isLandscape,
                              onTap: () => onSlotTap(slot),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeckSlot {
  const _DeckSlot({
    required this.label,
    required this.appName,
    required this.hue,
    this.icon,
  });

  final String label;
  final String? appName;
  final Color hue;
  final String? icon;

  _DeckSlot copyWith({String? appName, String? icon}) {
    return _DeckSlot(
      label: label,
      appName: appName ?? this.appName,
      hue: hue,
      icon: icon ?? this.icon,
    );
  }
}

class _ProfileAppTile extends StatelessWidget {
  const _ProfileAppTile({
    required this.slot,
    required this.disabled,
    required this.isLandscape,
    required this.onTap,
  });

  final _DeckSlot slot;
  final bool disabled;
  final bool isLandscape;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final iconText = _iconLabel(slot.icon, slot.appName);
    final iconBytes = _decodeIconBytes(slot.icon);
    final iconUrl = _iconUrl(slot.icon);
    final borderColor = slot.hue.withValues(alpha: 0.45);

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: disabled ? 0.65 : 1,
      child: GestureDetector(
        onTap: disabled ? null : onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: isLandscape ? 8 : 10, vertical: isLandscape ? 10 : 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final side = constraints.maxWidth;
              final iconSize = side * (isLandscape ? 0.56 : 0.72);
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: iconSize,
                    height: iconSize,
                    child: Center(
                      child: _SlotIcon(
                        bytes: iconBytes,
                        url: iconUrl,
                        source: slot.icon,
                        label: iconText,
                        size: iconSize * 0.92,
                        textStyle: AppTextStyles.title.copyWith(
                          fontSize: iconSize * (isLandscape ? 0.44 : 0.48),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: isLandscape ? 6 : 8),
                  Text(
                    slot.appName ?? 'Empty slot',
                    style: AppTextStyles.subtitle.copyWith(fontSize: isLandscape ? 9 : 10),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SlotIcon extends StatelessWidget {
  const _SlotIcon({
    required this.bytes,
    required this.url,
    required this.source,
    required this.label,
    required this.size,
    required this.textStyle,
  });

  final Uint8List? bytes;
  final String? url;
  final String? source;
  final String label;
  final double size;
  final TextStyle textStyle;

  @override
  Widget build(BuildContext context) {
    if (bytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.22),
        child: Image.memory(
          bytes!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
        ),
      );
    }
    if (url != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.22),
        child: Image.network(
          url!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, __, ___) => Text(label, style: textStyle),
        ),
      );
    }
    if (source != null) {
      final localImage = buildLocalImage(
        source: source!,
        size: size,
        borderRadius: BorderRadius.circular(size * 0.22),
        errorWidget: Text(label, style: textStyle),
      );
      if (localImage != null) {
        return localImage;
      }
    }
    return Text(label, style: textStyle);
  }
}

String _iconLabel(String? icon, String? appName) {
  final fallback = (appName ?? '?').characters.first.toUpperCase();
  if (icon == null || icon.isEmpty) return fallback;
  if (_looksLikeImage(icon)) return fallback;
  return icon.characters.first.toUpperCase();
}

String? _iconUrl(String? icon) {
  if (icon == null) return null;
  if (icon.startsWith('http://') || icon.startsWith('https://')) {
    return icon;
  }
  return null;
}

Uint8List? _decodeIconBytes(String? icon) {
  if (icon == null || icon.isEmpty) return null;
  final dataUri = RegExp(r'^data:image\/[a-zA-Z]+;base64,');
  String? base64;
  if (dataUri.hasMatch(icon)) {
    base64 = icon.replaceFirst(dataUri, '');
  } else if (RegExp(r'^[A-Za-z0-9+/_=\r\n-]+$').hasMatch(icon) && icon.length > 16) {
    base64 = icon;
  }
  if (base64 == null) return null;
  try {
    return base64Decode(_normalizeBase64(base64));
  } catch (_) {
    return null;
  }
}

bool _looksLikeImage(String icon) {
  if (icon.startsWith('http://') || icon.startsWith('https://')) return true;
  if (icon.startsWith('data:image/')) return true;
  if (icon.startsWith('file://')) return true;
  if (icon.startsWith('/')) return true;
  if (RegExp(r'^[A-Za-z]:[\\/]').hasMatch(icon)) return true;
  return RegExp(r'^[A-Za-z0-9+/_=\r\n-]+$').hasMatch(icon) && icon.length > 16;
}

String _normalizeBase64(String input) {
  var output = input.trim().replaceAll('-', '+').replaceAll('_', '/');
  final mod = output.length % 4;
  if (mod != 0) {
    output = output.padRight(output.length + (4 - mod), '=');
  }
  return output;
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.success, required this.message});

  final bool success;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: success ? AppColors.secondary.withValues(alpha: 0.15) : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: success ? AppColors.secondary : AppColors.stroke),
      ),
      child: Row(
        children: [
          Icon(
            success ? Icons.check_circle_rounded : Icons.error_outline_rounded,
            color: success ? AppColors.secondary : Colors.white70,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.body,
            ),
          ),
        ],
      ),
    );
  }
}

class _DeckStatusRow extends StatelessWidget {
  const _DeckStatusRow({
    required this.paired,
    required this.refreshing,
    required this.onRefresh,
    required this.onPair,
  });

  final bool paired;
  final bool refreshing;
  final VoidCallback onRefresh;
  final VoidCallback onPair;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: AppColors.surfaceMuted,
            border: Border.all(color: AppColors.stroke),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                paired ? Icons.check_circle_rounded : Icons.cloud_off_rounded,
                color: paired ? AppColors.secondary : Colors.white60,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                paired ? 'Connected' : 'Not paired',
                style: AppTextStyles.subtitle,
              ),
            ],
          ),
        ),
        if (paired)
          OutlinedButton(
            onPressed: refreshing ? null : onRefresh,
            child: refreshing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Refresh deck'),
          ),
      ],
    );
  }
}
