import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/myanpass_theme.dart';

/// Lightweight, pure-Flutter split-flap counter inspired by airport / university
/// enrollment boards.
///
/// Performance guarantees:
/// - Wrapped in a [RepaintBoundary] so animation ticks repaint only the digits.
/// - Driven by a single [AnimationController] (`Curves.easeOutCubic`, ~800ms).
/// - Zero blur/backdrop filters and zero per-frame widget tree churn.
/// - Skips animation immediately when `MediaQuery.disableAnimationsOf(context)` is true.
class FlipCounterText extends StatefulWidget {
  const FlipCounterText({
    super.key,
    required this.value,
    this.compact = false,
    this.muted = false,
    this.duration = const Duration(milliseconds: 800),
    this.replayTrigger = 0,
  });

  final int value;
  final bool compact;
  final bool muted;
  final Duration duration;

  /// Optional monotonic counter; incrementing forces a replay from `0`.
  final int replayTrigger;

  @override
  State<FlipCounterText> createState() => _FlipCounterTextState();
}

class _FlipCounterTextState extends State<FlipCounterText> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curved;
  int _from = 0;
  int _to = 0;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _to = math.max(0, widget.value);
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _curved = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _startAnimation(from: 0, to: math.max(0, widget.value));
    }
  }

  @override
  void didUpdateWidget(covariant FlipCounterText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    final nextVal = math.max(0, widget.value);
    if (oldWidget.replayTrigger != widget.replayTrigger) {
      _startAnimation(from: 0, to: nextVal);
    } else if (oldWidget.value != widget.value) {
      final current = _lerpValue().round();
      _startAnimation(from: current, to: nextVal);
    }
  }

  void _startAnimation({required int from, required int to}) {
    _from = from;
    _to = to;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations || from == to) {
      _controller.value = 1.0;
      return;
    }
    _controller.forward(from: 0.0);
  }

  double _lerpValue() {
    final t = _curved.value;
    return _from + (_to - _from) * t;
  }

  @override
  void dispose() {
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  static String _formatWithCommas(int number) {
    final raw = number.toString();
    if (raw.length <= 3) return raw;
    final sb = StringBuffer();
    for (int i = 0; i < raw.length; i++) {
      if (i > 0 && (raw.length - i) % 3 == 0) {
        sb.write(',');
      }
      sb.write(raw[i]);
    }
    return sb.toString();
  }

  @override
  Widget build(BuildContext context) {
    final palette = MyanPassPalette.of(context);
    final isDark = palette.isDark;

    final tileBg = widget.muted
        ? (isDark ? const Color(0xFF1A222D) : const Color(0xFFF1F5F9))
        : (isDark ? const Color(0xFF232D3B) : const Color(0xFFF8FAFC));
    final tileBorder = widget.muted
        ? palette.borderSubtle
        : (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1));
    final dividerColor = isDark
        ? const Color(0x55000000)
        : const Color(0x180F172A);
    final textColor = widget.muted
        ? palette.textMuted
        : (widget.compact ? palette.textPrimary : palette.textPrimary);

    final fontSize = widget.compact ? 22.0 : 38.0;
    final tileWidth = widget.compact ? 22.0 : 36.0;
    final tileHeight = widget.compact ? 30.0 : 50.0;
    final tileRadius = widget.compact ? 6.0 : 9.0;
    final tileGap = widget.compact ? 2.5 : 4.0;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _curved,
        builder: (context, _) {
          final continuous = _lerpValue();
          final displayedInt = _controller.value >= 1.0 ? _to : continuous.round();
          final formatted = _formatWithCommas(displayedInt);
          final isAnimating = _controller.isAnimating;

          // Map each digit index (from right) to its decimal place value (1, 10, 100...)
          final totalDigits = formatted.replaceAll(',', '').length;
          int digitCursor = 0;

          final children = <Widget>[];
          for (int i = 0; i < formatted.length; i++) {
            final ch = formatted[i];
            if (ch == ',') {
              children.add(
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: widget.compact ? 1 : 2),
                  child: Text(
                    ',',
                    style: TextStyle(
                      fontSize: fontSize * 0.82,
                      fontWeight: FontWeight.w700,
                      color: palette.textMuted,
                      height: 1.0,
                    ),
                  ),
                ),
              );
              continue;
            }

            final powerFromRight = totalDigits - 1 - digitCursor;
            digitCursor++;
            final placeValue = math.pow(10, powerFromRight).toDouble();
            double tilt = 0.0;
            if (isAnimating && _to != _from) {
              // Subtle vertical split-flap nod when this digit's place is actively changing
              final fromDigit = (_from ~/ placeValue.toInt()) % 10;
              final toDigit = (_to ~/ placeValue.toInt()) % 10;
              final placeActive = (_to - _from).abs() >= placeValue || fromDigit != toDigit;
              if (placeActive) {
                final frac = (continuous / placeValue) % 1.0;
                tilt = math.sin(frac * math.pi) * (widget.compact ? 0.22 : 0.26);
              }
            }

            Widget tile = Container(
              width: tileWidth,
              height: tileHeight,
              margin: EdgeInsets.only(right: i == formatted.length - 1 ? 0 : tileGap),
              decoration: BoxDecoration(
                color: tileBg,
                borderRadius: BorderRadius.circular(tileRadius),
                border: Border.all(color: tileBorder, width: widget.compact ? 0.9 : 1.1),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    ch,
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                      height: 1.0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  // Subtle split-flap center hinge line
                  Positioned(
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Container(
                        height: 1,
                        color: dividerColor,
                      ),
                    ),
                  ),
                ],
              ),
            );

            if (tilt != 0.0) {
              tile = Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0022)
                  ..rotateX(tilt),
                child: tile,
              );
            }

            children.add(tile);
          }

          return Semantics(
            label: '$_to',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: children,
            ),
          );
        },
      ),
    );
  }
}
