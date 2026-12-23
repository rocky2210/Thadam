import 'package:flutter/material.dart';
import 'package:thadam/core/theme/palette/thadam_palette.dart';

/// Built-in theme presets for Thadam.
/// The accent is the AniList blue (#3DB4F2) on dark, and a deeper (#02A9FF) on light.
abstract final class ThadamPresets {
  // ─── Dark presets ─────────────────────────────────────────────────────────

  static const ThadamPalette darkDefault = ThadamPalette(
    brightness: Brightness.dark,
    background: Color(0xFF121413),
    surface: Color(0xFF1C2021),
    surfaceRaised: Color(0xFF242829),
    border: Color(0xFF42474A),
    accent: Color(0xFF3DB4F2),
    onAccent: Color(0xFFFFFFFF),
    star: Color(0xFFFFC107),
    success: Color(0xFF4CAF50),
    warning: Color(0xFFFF9800),
    error: Color(0xFFEF5350),
    info: Color(0xFF3DB4F2),
    text: Color(0xFFEAEAEA),
    textMuted: Color(0xFF888890),
    shadow: Color(0x66000000),
    scrim: Color(0xAA000000),
  );

  static const pastelYellow = 0xFFFFEBA6;
  static const ThadamPalette darkCharcoal = ThadamPalette(
    brightness: Brightness.dark,
    background: Color(0xFF1E1E1E),
    surface: Color(0xFF292929),
    surfaceRaised: Color(0xFF343434),
    border: Color(0xFF484848),
    accent: Color(pastelYellow),
    onAccent: Color(0xFF211F19),
    star: Color(0xFFFFDA80),
    success: Color(0xFF96D7AE),
    warning: Color(0xFFFFBA82),
    error: Color(0xFFFF9EAE),
    info: Color(0xFFA4CBED),
    text: Color(0xFFF7F5F0),
    textMuted: Color(0xFFB9B7B2),
    shadow: Color(0x66000000),
    scrim: Color(0xAA000000),
  );

  static const ThadamPalette darkAmoled = ThadamPalette(
    brightness: Brightness.dark,
    background: Color(0xFF000000),
    surface: Color(0xFF0A0A0A),
    surfaceRaised: Color(0xFF141414),
    border: Color(0xFF1F1F1F),
    accent: Color(0xFF03A9FF),
    onAccent: Color(0xFFFFFFFF),
    star: Color(0xFFFFC107),
    success: Color(0xFF4CAF50),
    warning: Color(0xFFFF9800),
    error: Color(0xFFEF5350),
    info: Color(0xFF03A9FF),
    text: Color(0xFFFFFFFF),
    textMuted: Color(0xFF777777),
    shadow: Color(0x99000000),
    scrim: Color(0xBB000000),
  );

  static const ThadamPalette darkSlate = ThadamPalette(
    brightness: Brightness.dark,
    background: Color(0xFF111827),
    surface: Color(0xFF1F2937),
    surfaceRaised: Color(0xFF374151),
    border: Color(0xFF4B5563),
    accent: Color(0xFF60A5FA),
    onAccent: Color(0xFF0D0D0F),
    star: Color(0xFFFBBF24),
    success: Color(0xFF34D399),
    warning: Color(0xFFFBBF24),
    error: Color(0xFFF87171),
    info: Color(0xFF60A5FA),
    text: Color(0xFFF9FAFB),
    textMuted: Color(0xFF9CA3AF),
    shadow: Color(0x66000000),
    scrim: Color(0xAA000000),
  );

  static const ThadamPalette darkNight = ThadamPalette(
    brightness: Brightness.dark,
    background: Color(0xFF0F0E17),
    surface: Color(0xFF1A1928),
    surfaceRaised: Color(0xFF252438),
    border: Color(0xFF302F45),
    accent: Color(0xFF7C6AFA),
    onAccent: Color(0xFFFFFFFF),
    star: Color(0xFFFFC107),
    success: Color(0xFF56CFB2),
    warning: Color(0xFFFFB300),
    error: Color(0xFFFF5370),
    info: Color(0xFF7C6AFA),
    text: Color(0xFFEFEEFF),
    textMuted: Color(0xFF8B8AA8),
    shadow: Color(0x77000000),
    scrim: Color(0xBB000000),
  );

  // ─── Light presets ────────────────────────────────────────────────────────

  static const ThadamPalette lightDefault = ThadamPalette(
    brightness: Brightness.light,
    background: Color(0xFFF5F5F7),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFEEEEF1),
    border: Color(0xFFDDDDE0),
    accent: Color(0xFF02A9FF),
    onAccent: Color(0xFFFFFFFF),
    star: Color(0xFFF59E0B),
    success: Color(0xFF16A34A),
    warning: Color(0xFFD97706),
    error: Color(0xFFDC2626),
    info: Color(0xFF02A9FF),
    text: Color(0xFF111111),
    textMuted: Color(0xFF666666),
    shadow: Color(0x1A000000),
    scrim: Color(0x88000000),
  );

  static const ThadamPalette lightPaper = ThadamPalette(
    brightness: Brightness.light,
    background: Color(0xFFFAF9F7),
    surface: Color(0xFFF0EDE8),
    surfaceRaised: Color(0xFFE5E0D8),
    border: Color(0xFFD4CDBF),
    accent: Color(0xFF3B82F6),
    onAccent: Color(0xFFFFFFFF),
    star: Color(0xFFF59E0B),
    success: Color(0xFF16A34A),
    warning: Color(0xFFD97706),
    error: Color(0xFFDC2626),
    info: Color(0xFF3B82F6),
    text: Color(0xFF1C1A17),
    textMuted: Color(0xFF6B6560),
    shadow: Color(0x14000000),
    scrim: Color(0x88000000),
  );

  static List<({String id, String name, ThadamPalette palette})> get allDark => [
    (id: 'default', name: 'Default', palette: darkDefault),
    (id: 'charcoal', name: 'Charcoal', palette: darkCharcoal),
    (id: 'amoled', name: 'AMOLED', palette: darkAmoled),
    (id: 'slate', name: 'Slate', palette: darkSlate),
    (id: 'night', name: 'Night', palette: darkNight),
  ];

  static List<({String id, String name, ThadamPalette palette})> get allLight => [
    (id: 'default', name: 'Default', palette: lightDefault),
    (id: 'paper', name: 'Paper', palette: lightPaper),
  ];

  static ThadamPalette darkById(String id) => allDark
      .firstWhere((e) => e.id == id, orElse: () => allDark.first)
      .palette;

  static ThadamPalette lightById(String id) => allLight
      .firstWhere((e) => e.id == id, orElse: () => allLight.first)
      .palette;
}
