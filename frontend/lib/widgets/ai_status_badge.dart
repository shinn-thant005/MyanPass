import 'package:flutter/material.dart';

import '../models/enums.dart';

class AiStatusBadge extends StatelessWidget {
  const AiStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  final AiStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border, icon, tooltip) = switch (status) {
      AiStatus.localRuleEngine => (
          const Color(0xFFEEF2FF),
          const Color(0xFF3730A3),
          const Color(0xFFC7D2FE),
          Icons.rule_folder_outlined,
          'Deterministic Java rule engine active (app.ai.mode=mock).',
        ),
      AiStatus.fastApiConnected => (
          const Color(0xFFECFDF5),
          const Color(0xFF065F46),
          const Color(0xFFA7F3D0),
          Icons.auto_awesome,
          'Connected to Python FastAPI + local LLM microservice.',
        ),
      AiStatus.degraded => (
          const Color(0xFFFFFBEB),
          const Color(0xFF92400E),
          const Color(0xFFFCD34D),
          Icons.warning_amber_rounded,
          'FastAPI unreachable or timed out (>5s). Using local rule fallback.',
        ),
    };

    return Tooltip(
      message: tooltip,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 12,
          vertical: compact ? 4 : 7,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: compact ? 14 : 16, color: fg),
            const SizedBox(width: 6),
            Text(
              status.badgeLabel,
              style: TextStyle(
                fontSize: compact ? 10.5 : 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
