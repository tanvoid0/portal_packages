import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../motion/portal_haptics.dart';
import '../theme/portal_ui_theme.dart';
import '../tokens/design_tokens.dart';

/// A tape you drag under a needle to set a number, with a tick felt on every
/// step and a coast to the nearest one when let go. Always pair it with -/+
/// buttons: a drag is not the only way in.
class PortalRuler extends StatefulWidget {
  const PortalRuler({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.onChanged,
    required this.semanticLabel,
    this.majorEvery = 4,
    this.format = _plain,
  }) : assert(step > 0 && max > min);

  final double value, min, max, step;
  final ValueChanged<double> onChanged;
  final String semanticLabel;

  /// Every n-th step, counted from zero, gets a tall mark and a number.
  final int majorEvery;
  final String Function(double) format;

  static String _plain(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : '$v';

  static const gap = 14.0;

  @override
  State<PortalRuler> createState() => _PortalRulerState();
}

class _PortalRulerState extends State<PortalRuler>
    with SingleTickerProviderStateMixin {
  /// Tape position in steps from [PortalRuler.min].
  late final _at = AnimationController.unbounded(vsync: this, value: _index)
    ..addListener(_report);
  bool _held = false;

  double get _index => (widget.value - widget.min) / widget.step;
  int get _last => ((widget.max - widget.min) / widget.step).round();

  void _report() {
    if (!_held) return;
    final i = _at.value.round().clamp(0, _last);
    if (i == _index.round()) return;
    PortalHaptics.selection();
    widget.onChanged(widget.min + i * widget.step);
  }

  @override
  void didUpdateWidget(PortalRuler old) {
    super.didUpdateWidget(old);
    if (_held || (_at.value - _index).abs() < .001) return;
    _glide(_index, 0);
  }

  TickerFuture? _glide(double to, double velocity) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _at.value = to;
      return null;
    }
    return _at.animateWith(
      SpringSimulation(PortalMotion.spatialDefault, _at.value, to, velocity),
    );
  }

  void _release(double pixelsPerSecond) {
    final v = -pixelsPerSecond / PortalRuler.gap;
    final to = (_at.value + v * .16).round().clamp(0, _last).toDouble();
    // Stay "held" while it coasts, so the steps it passes are reported.
    final run = _glide(to, v);
    if (run == null) {
      _held = false;
    } else {
      run.whenComplete(() => _held = false);
    }
  }

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  void _nudge(int by) {
    final i = (_index.round() + by).clamp(0, _last);
    widget.onChanged(widget.min + i * widget.step);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = PortalUiTheme.of(context).tokens;
    String said(int by) => widget.format(
          (widget.value + by * widget.step).clamp(widget.min, widget.max),
        );
    return Semantics(
      slider: true,
      label: widget.semanticLabel,
      value: widget.format(widget.value),
      increasedValue: said(1),
      decreasedValue: said(-1),
      onIncrease: () => _nudge(1),
      onDecrease: () => _nudge(-1),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) {
          _at.stop();
          _held = true;
        },
        onHorizontalDragUpdate: (d) => _at.value =
            (_at.value - d.delta.dx / PortalRuler.gap).clamp(-1.5, _last + 1.5),
        onHorizontalDragEnd: (d) => _release(d.velocity.pixelsPerSecond.dx),
        onHorizontalDragCancel: () => _release(0),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(
            colors: [
              Colors.transparent, Colors.black, Colors.black, Colors.transparent,
            ],
            stops: [0, .22, .78, 1],
          ).createShader(r),
          child: CustomPaint(
            size: const Size(double.infinity, 66),
            painter: _TapePainter(
              at: _at,
              last: _last,
              major: widget.majorEvery,
              offset: (widget.min / widget.step).round(),
              label: (i) => widget.format(widget.min + i * widget.step),
              needleColor: cs.primary,
              markColor: cs.onSurface,
              labelStyle: t.textStyles.caption.copyWith(
                fontFamily: t.typeScale.fontFamily,
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TapePainter extends CustomPainter {
  _TapePainter({
    required this.at,
    required this.last,
    required this.major,
    required this.offset,
    required this.label,
    required this.needleColor,
    required this.markColor,
    required this.labelStyle,
  }) : super(repaint: at);

  final Animation<double> at;
  final int last, major, offset;
  final String Function(int) label;
  final Color needleColor, markColor;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.width / 2;
    final reach = (mid / PortalRuler.gap).ceil() + 2;
    final p = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final from = (at.value.floor() - reach).clamp(0, last);
    final to = (at.value.ceil() + reach).clamp(0, last);
    for (var i = from; i <= to; i++) {
      final x = mid + (i - at.value) * PortalRuler.gap;
      final tall = (i + offset) % major == 0;
      // Marks rise as they near the needle, like a tape bent over a drum.
      final near = (1 - (x - mid).abs() / 70).clamp(0.0, 1.0);
      canvas.drawLine(
        Offset(x, 10),
        Offset(x, 10 + (tall ? 24 : 13) + 4 * near),
        p..color = markColor.withValues(alpha: tall ? .8 : .35 + .3 * near),
      );
      if (tall) {
        final tp = TextPainter(
          text: TextSpan(text: label(i), style: labelStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x - tp.width / 2, 43));
        tp.dispose();
      }
    }
    canvas.drawLine(
      Offset(mid, 5),
      Offset(mid, 37),
      Paint()
        ..color = needleColor
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_TapePainter o) =>
      o.last != last || o.offset != offset || o.needleColor != needleColor ||
      o.markColor != markColor || o.labelStyle != labelStyle;
}
