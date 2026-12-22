import 'package:flutter/material.dart';

/// The colours of the station card, in one place instead of hardcoded.
class TimelineTheme {
  const TimelineTheme._();

  static const Color background = Color(0xFF0E1815);
  static const Color card = Color(0xFF16251F);
  static const Color line = Color(0xFF2B4138);
  static const Color green = Color(0xFF2FD08F);
  static const Color deepGreen = Color(0xFF14684A);
  static const Color amber = Color(0xFFF4B840);
  static const Color grey = Color(0xFF35463F);

  static const double cardRadius = 16;

  /// Only the TTE quota needs a TTE to allot the berth. Every other quota is
  /// printed as the data gives it, with no meaning guessed.
  static bool needsTte(String quota) => quota.trim().toUpperCase() == 'TTE';
}
