import 'dart:io';

import 'package:flutter/material.dart';

Widget? buildLocalImage({
  required String source,
  required double size,
  required BorderRadius borderRadius,
  BoxFit fit = BoxFit.cover,
  FilterQuality filterQuality = FilterQuality.high,
  Widget? errorWidget,
}) {
  final path = _resolvePath(source);
  if (path == null) return null;
  final file = File(path);
  if (!file.existsSync()) return null;
  return ClipRRect(
    borderRadius: borderRadius,
    child: Image.file(
      file,
      width: size,
      height: size,
      fit: fit,
      filterQuality: filterQuality,
      errorBuilder: (_, __, ___) => errorWidget ?? const SizedBox.shrink(),
    ),
  );
}

String? _resolvePath(String source) {
  if (source.isEmpty) return null;
  if (source.startsWith('file://')) {
    final uri = Uri.tryParse(source);
    if (uri == null) return null;
    return uri.toFilePath(windows: Platform.isWindows);
  }
  if (source.startsWith('/')) {
    return source;
  }
  if (RegExp(r'^[A-Za-z]:[\\/]').hasMatch(source)) {
    return source;
  }
  return null;
}
