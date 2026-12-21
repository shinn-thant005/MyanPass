import 'package:flutter/material.dart';

import '../models/enums.dart';

/// Semantic light/dark surface, genogram, and connector tokens (zero external packages).
@immutable
class MyanPassPalette extends ThemeExtension<MyanPassPalette> {
  const MyanPassPalette({
    required this.isDark,
    required this.canvasBg,
    required this.canvasGridDot,
    required this.surface,
    required this.surfaceMuted,
    required this.surfaceSubtle,
    required this.border,
    required this.borderSubtle,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentTeal,
    required this.frameFill,
    required this.frameBorder,
    required this.linePrimary,
    required this.lineSecondary,
    required this.lineDivorced,
    required this.lineHistory,
    required this.maleFill,
    required this.maleBorder,
    required this.femaleFill,
    required this.femaleBorder,
    required this.unknownFill,
    required this.unknownBorder,
    required this.deceasedFill,
    required this.deceasedBorder,
    required this.deceasedX,
    required this.pillDivorcedBg,
    required this.pillDivorcedFg,
    required this.pillDivorcedBorder,
    required this.pillHistoryBg,
    required this.pillHistoryFg,
    required this.pillHistoryBorder,
    required this.aiBannerBg,
    required this.aiBannerFg,
    required this.aiBannerBorder,
    required this.errorBg,
    required this.errorFg,
    required this.errorBorder,
    required this.linkTargetBg,
    required this.viewPillBg,
    required this.viewPillFg,
    required this.viewPillBorder,
    required this.historyChipSelectedBg,
    required this.historyChipSelectedFg,
    required this.sidebarBg,
    required this.sidebarActiveBg,
    required this.sidebarActiveFg,
    required this.headerBg,
    required this.chipActiveBg,
    required this.chipActiveFg,
    required this.composerBg,
    required this.composerSendBg,
    required this.composerSendFg,
    required this.statusOnline,
    required this.statusFallback,
  });

  final bool isDark;
  final Color canvasBg;
  final Color canvasGridDot;
  final Color surface;
  final Color surfaceMuted;
  final Color surfaceSubtle;
  final Color border;
  final Color borderSubtle;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accentTeal;
  final Color frameFill;
  final Color frameBorder;
  final Color linePrimary;
  final Color lineSecondary;
  final Color lineDivorced;
  final Color lineHistory;
  final Color maleFill;
  final Color maleBorder;
  final Color femaleFill;
  final Color femaleBorder;
  final Color unknownFill;
  final Color unknownBorder;
  final Color deceasedFill;
  final Color deceasedBorder;
  final Color deceasedX;
  final Color pillDivorcedBg;
  final Color pillDivorcedFg;
  final Color pillDivorcedBorder;
  final Color pillHistoryBg;
  final Color pillHistoryFg;
  final Color pillHistoryBorder;
  final Color aiBannerBg;
  final Color aiBannerFg;
  final Color aiBannerBorder;
  final Color errorBg;
  final Color errorFg;
  final Color errorBorder;
  final Color linkTargetBg;
  final Color viewPillBg;
  final Color viewPillFg;
  final Color viewPillBorder;
  final Color historyChipSelectedBg;
  final Color historyChipSelectedFg;
  final Color sidebarBg;
  final Color sidebarActiveBg;
  final Color sidebarActiveFg;
  final Color headerBg;
  final Color chipActiveBg;
  final Color chipActiveFg;
  final Color composerBg;
  final Color composerSendBg;
  final Color composerSendFg;
  final Color statusOnline;
  final Color statusFallback;

  static const MyanPassPalette light = MyanPassPalette(
    isDark: false,
    canvasBg: Color(0xFFFFFFFF),
    canvasGridDot: Color(0x73CBD5E1),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFF8FAFC),
    surfaceSubtle: Color(0xFFF1F5F9),
    border: Color(0xFFE2E8F0),
    borderSubtle: Color(0xFFEDF2F7),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF334155),
    textMuted: Color(0xFF64748B),
    accent: Color(0xFF0F4C5C),
    accentTeal: Color(0xFF0F766E),
    frameFill: Color(0x8CFFFFFF),
    frameBorder: Color(0x9B94A3B8),
    linePrimary: Color(0xFF334155),
    lineSecondary: Color(0xFF475569),
    lineDivorced: Color(0xFF92400E),
    lineHistory: Color(0xFF64748B),
    maleFill: Color(0xFFEEF2FF),
    maleBorder: Color(0xFF6366F1),
    femaleFill: Color(0xFFFFFBEB),
    femaleBorder: Color(0xFFD97706),
    unknownFill: Color(0xFFECFDF5),
    unknownBorder: Color(0xFF059669),
    deceasedFill: Color(0xFFE2E8F0),
    deceasedBorder: Color(0xFF64748B),
    deceasedX: Color(0xFF475569),
    pillDivorcedBg: Color(0xFFFFFBEB),
    pillDivorcedFg: Color(0xFF92400E),
    pillDivorcedBorder: Color(0xFFFCD34D),
    pillHistoryBg: Color(0xFFF8FAFC),
    pillHistoryFg: Color(0xFF475569),
    pillHistoryBorder: Color(0xFFCBD5E1),
    aiBannerBg: Color(0xFFEEF2FF),
    aiBannerFg: Color(0xFF312E81),
    aiBannerBorder: Color(0xFFC7D2FE),
    errorBg: Color(0xFFFEF2F2),
    errorFg: Color(0xFF991B1B),
    errorBorder: Color(0xFFFECACA),
    linkTargetBg: Color(0xFFCCFBF1),
    viewPillBg: Color(0xFFEEF2FF),
    viewPillFg: Color(0xFF3730A3),
    viewPillBorder: Color(0xFFC7D2FE),
    historyChipSelectedBg: Color(0xFFFEF3C7),
    historyChipSelectedFg: Color(0xFF92400E),
    sidebarBg: Color(0xFFF3F6F9),
    sidebarActiveBg: Color(0xFFE5ECF3),
    sidebarActiveFg: Color(0xFF0F172A),
    headerBg: Color(0xFFFFFFFF),
    chipActiveBg: Color(0xFF1E3A5F),
    chipActiveFg: Color(0xFFFFFFFF),
    composerBg: Color(0xFFFFFFFF),
    composerSendBg: Color(0xFF0F2942),
    composerSendFg: Color(0xFFFFFFFF),
    statusOnline: Color(0xFF16A34A),
    statusFallback: Color(0xFFF59E0B),
  );

  static const MyanPassPalette dark = MyanPassPalette(
    isDark: true,
    canvasBg: Color(0xFF14181F),
    canvasGridDot: Color(0x99334155),
    surface: Color(0xFF1B222C),
    surfaceMuted: Color(0xFF171D26),
    surfaceSubtle: Color(0xFF232C39),
    border: Color(0xFF2A3443),
    borderSubtle: Color(0xFF222B38),
    textPrimary: Color(0xFFF1F5F9),
    textSecondary: Color(0xFFCBD5E1),
    textMuted: Color(0xFF94A3B8),
    accent: Color(0xFF7CB4F8),
    accentTeal: Color(0xFF2DD4BF),
    frameFill: Color(0x901B222C),
    frameBorder: Color(0xFF3C4A5E),
    linePrimary: Color(0xFFCBD5E1),
    lineSecondary: Color(0xFF94A3B8),
    lineDivorced: Color(0xFFF59E0B),
    lineHistory: Color(0xFF94A3B8),
    maleFill: Color(0xFF1D2940),
    maleBorder: Color(0xFF7CB4F8),
    femaleFill: Color(0xFF3A2E1A),
    femaleBorder: Color(0xFFFBBF24),
    unknownFill: Color(0xFF14332C),
    unknownBorder: Color(0xFF34D399),
    deceasedFill: Color(0xFF273244),
    deceasedBorder: Color(0xFF94A3B8),
    deceasedX: Color(0xFFE2E8F0),
    pillDivorcedBg: Color(0xFF1B222C),
    pillDivorcedFg: Color(0xFFFCD34D),
    pillDivorcedBorder: Color(0xFFB45309),
    pillHistoryBg: Color(0xFF1B222C),
    pillHistoryFg: Color(0xFFCBD5E1),
    pillHistoryBorder: Color(0xFF475569),
    aiBannerBg: Color(0xFF1C2638),
    aiBannerFg: Color(0xFFBFDBFE),
    aiBannerBorder: Color(0xFF314A70),
    errorBg: Color(0xFF3A1C1F),
    errorFg: Color(0xFFFCA5A5),
    errorBorder: Color(0xFF7F1D1D),
    linkTargetBg: Color(0xFF134E4A),
    viewPillBg: Color(0xFF1C2B42),
    viewPillFg: Color(0xFFBFDBFE),
    viewPillBorder: Color(0xFF3B6699),
    historyChipSelectedBg: Color(0xFF3F2E12),
    historyChipSelectedFg: Color(0xFFFCD34D),
    sidebarBg: Color(0xFF0E1218),
    sidebarActiveBg: Color(0xFF1C2B42),
    sidebarActiveFg: Color(0xFF7CB4F8),
    headerBg: Color(0xFF14181F),
    chipActiveBg: Color(0xFF7CB4F8),
    chipActiveFg: Color(0xFF0F172A),
    composerBg: Color(0xFF1B222C),
    composerSendBg: Color(0xFF7CB4F8),
    composerSendFg: Color(0xFF0F172A),
    statusOnline: Color(0xFF22C55E),
    statusFallback: Color(0xFFF59E0B),
  );

  static MyanPassPalette of(BuildContext context) {
    return Theme.of(context).extension<MyanPassPalette>() ??
        (Theme.of(context).brightness == Brightness.dark ? dark : light);
  }

  Color severityAccent(Severity severity) {
    if (!isDark) {
      return switch (severity) {
        Severity.low => const Color(0xFF0284C7),
        Severity.medium => const Color(0xFFD97706),
        Severity.high => const Color(0xFFEA580C),
        Severity.critical => const Color(0xFFDC2626),
      };
    }
    return switch (severity) {
      Severity.low => const Color(0xFF38BDF8),
      Severity.medium => const Color(0xFFFBBF24),
      Severity.high => const Color(0xFFFB923C),
      Severity.critical => const Color(0xFFF87171),
    };
  }

  Color severitySurface(Severity severity) {
    if (!isDark) {
      return switch (severity) {
        Severity.low => const Color(0xFFF0F9FF),
        Severity.medium => const Color(0xFFFFFBEB),
        Severity.high => const Color(0xFFFFF7ED),
        Severity.critical => const Color(0xFFFEF2F2),
      };
    }
    return switch (severity) {
      Severity.low => const Color(0xFF132A3E),
      Severity.medium => const Color(0xFF352811),
      Severity.high => const Color(0xFF3A2113),
      Severity.critical => const Color(0xFF3A1A1E),
    };
  }

  @override
  MyanPassPalette copyWith({bool? isDark}) => this;

  @override
  MyanPassPalette lerp(ThemeExtension<MyanPassPalette>? other, double t) {
    if (other is! MyanPassPalette) return this;
    return t < 0.5 ? this : other;
  }
}
