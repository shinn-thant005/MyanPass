import 'package:flutter/material.dart';

import '../models/enums.dart';
import '../theme/myanpass_theme.dart';

/// Compact grouped dropdown selector replacing the sprawling horizontal row
/// of hierarchy [ViewMode] pills.
class ViewModeDropdown extends StatelessWidget {
  const ViewModeDropdown({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final ViewMode value;
  final ValueChanged<ViewMode> onChanged;

  static String displayLabel(ViewMode mode) =>
      mode == ViewMode.standard ? 'မိသားစု' : mode.label;

  static IconData _modeIcon(ViewMode mode) {
    return switch (mode) {
      ViewMode.standard => Icons.family_restroom_outlined,
      ViewMode.profession => Icons.work_outline_rounded,
      ViewMode.city => Icons.location_city_outlined,
      ViewMode.originCity => Icons.home_outlined,
      ViewMode.race => Icons.groups_outlined,
      ViewMode.nationality => Icons.flag_outlined,
      ViewMode.religion => Icons.temple_buddhist_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = MyanPassPalette.of(context);

    PopupMenuEntry<ViewMode> groupHeader(String title) {
      return PopupMenuItem<ViewMode>(
        enabled: false,
        height: 28,
        child: Text(
          title,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: palette.textMuted,
            letterSpacing: 0.2,
          ),
        ),
      );
    }

    PopupMenuEntry<ViewMode> modeItem(ViewMode mode) {
      final isSelected = mode == value;
      return PopupMenuItem<ViewMode>(
        value: mode,
        height: 38,
        child: Row(
          children: [
            Icon(
              _modeIcon(mode),
              size: 16,
              color: isSelected ? palette.accent : palette.textSecondary,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                displayLabel(mode),
                style: TextStyle(
                  fontSize: 12.8,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? palette.accent : palette.textPrimary,
                ),
              ),
            ),
            if (isSelected)
              Icon(Icons.check_rounded, size: 16, color: palette.accent),
          ],
        ),
      );
    }

    return PopupMenuButton<ViewMode>(
      tooltip: 'ပြသမှုပုံစံ ရွေးချယ်ရန်',
      color: palette.surface,
      elevation: 6,
      offset: const Offset(0, 42),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: palette.border),
      ),
      onSelected: onChanged,
      itemBuilder: (_) => [
        groupHeader('အခြေခံ'),
        modeItem(ViewMode.standard),
        const PopupMenuDivider(height: 8),
        groupHeader('လူမှုရေး / နေထိုင်မှု'),
        modeItem(ViewMode.profession),
        modeItem(ViewMode.city),
        modeItem(ViewMode.originCity),
        const PopupMenuDivider(height: 8),
        groupHeader('ကိုယ်ရေးအချက်အလက်'),
        modeItem(ViewMode.race),
        modeItem(ViewMode.nationality),
        modeItem(ViewMode.religion),
      ],
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: value == ViewMode.standard ? palette.surface : palette.viewPillBg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: value == ViewMode.standard ? palette.border : palette.viewPillBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.layers_outlined,
              size: 16,
              color: value == ViewMode.standard ? palette.textSecondary : palette.accent,
            ),
            const SizedBox(width: 6),
            Text(
              'ပြသမှုပုံစံ:',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: palette.textMuted,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              displayLabel(value),
              style: TextStyle(
                fontSize: 12.2,
                fontWeight: FontWeight.w700,
                color: value == ViewMode.standard ? palette.textPrimary : palette.viewPillFg,
              ),
            ),
            const SizedBox(width: 3),
            Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: palette.textMuted),
          ],
        ),
      ),
    );
  }
}
