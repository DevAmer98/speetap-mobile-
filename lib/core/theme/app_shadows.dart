import 'package:flutter/material.dart';
import 'app_colors.dart';

class AppShadows {
  static const List<BoxShadow> soft = [
    BoxShadow(
      color: AppColors.cardShadow,
      blurRadius: 20,
      spreadRadius: 2,
      offset: Offset(0, 10),
    ),
  ];
}
