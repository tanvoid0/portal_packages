import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../motion/portal_haptics.dart';
import '../tokens/design_tokens.dart';

/// The round check: it springs, the tick draws itself, and petals fly off.
/// The burst plays only when a person ticks it, never on first build or undo.
class PortalCheckDot extends StatefulWidget {
  const PortalCheckDot({
    super.key,
    required this.checked,
    required this.label,
    this.onChanged,
    this.checkedColor,
    this.size = 30,
  });

  final bool checked;

  /// What a tap does now, e.g. "Mark bananas as bought". Also the tooltip.
  final String label;
  final ValueChanged<bool>? onChanged;
  final Color? checkedColor;
  final double size;

  @override
  State<PortalCheckDot> createState() => _PortalCheckDotState();
}

class _PortalCheckDotState extends State<PortalCheckDot>
    with TickerProviderStateMixin {
  late final _on = AnimationController.unbounded(
    vsync: this,
    value: widget.checked ? 1 : 0,
  );
  late final _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void didUpdateWidget(PortalCheckDot old) {
    super.didUpdateWidget(old);
    if (old.checked == widget.checked) return;
    final to = widget.checked ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _on.value = to;
      return;
    }
    _on.animateWith(
      SpringSimulation(PortalMotion.spatialFast, _on.value, to, 0),
    );
    if (widget.checked) _burst.forward(from: 0);
  }

  @override
  void dispose() {
    _on.dispose();
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tap = widget.onChanged == null
        ? null
        : () {
            widget.checked
                ? PortalHaptics.selection()
                : PortalHaptics.success();
            widget.onChanged!(!widget.checked);
          };
    return Semantics(
      checked: widget.checked,
      enabled: tap != null,
      label: widget.label,
      onTap: tap,
      excludeSemantics: true,
      child: Tooltip(
        message: widget.label,
        excludeFromSemantics: true,
        child: InkResponse(
          onTap: tap,
          radius: 26,
          child: SizedBox.square(
            dimension: 48,
            child: AnimatedBuilder(
              animation: Listenable.merge([_on, _burst]),
              builder: (_, __) => CustomPaint(
                painter: _DotPainter(
                  on: _on.value,
                  burst: _burst.value,
                  color: widget.checkedColor ?? cs.primary,
                  tickColor: cs.onPrimary,
                  ringColor: cs.outline,
                  size: widget.size,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DotPainter extends CustomPainter {
  const _DotPainter({
    required this.on,
    required this.burst,
    required this.color,
    required this.tickColor,
    required this.ringColor,
    required this.size,
  });

  final double on, burst, size;
  final Color color, tickColor, ringColor;

  @override
  void paint(Canvas canvas, Size box) {
    final c = box.center(Offset.zero);
    final r = size / 2;
    final t = on.clamp(0.0, 1.0);
    if (t < 1) {
      canvas.drawCircle(
        c,
        r * .88,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = ringColor.withValues(alpha: ringColor.a * (1 - t)),
      );
    }
    if (on > 0) canvas.drawCircle(c, r * on, Paint()..color = color);
    if (t > .15) {
      final tick = Path()
        ..moveTo(c.dx - r * .42, c.dy + r * .04)
        ..lineTo(c.dx - r * .1, c.dy + r * .36)
        ..lineTo(c.dx + r * .46, c.dy - r * .32);
      final m = tick.computeMetrics().first;
      canvas.drawPath(
        m.extractPath(0, m.length * ((t - .15) / .85)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .22
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = tickColor,
      );
    }
    if (burst > 0 && burst < 1) {
      final out = Curves.easeOutCubic.transform(burst);
      final p = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.5 * (1 - burst)
        ..color = color;
      for (var i = 0; i < 9; i++) {
        final d = Offset.fromDirection(i * 2 * math.pi / 9 - math.pi / 2);
        canvas.drawLine(
          c + d * (r + 2 + 12 * out),
          c + d * (r + 4 + 17 * out),
          p,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DotPainter o) =>
      o.on != on || o.burst != burst || o.color != color ||
      o.ringColor != ringColor || o.tickColor != tickColor;
}
