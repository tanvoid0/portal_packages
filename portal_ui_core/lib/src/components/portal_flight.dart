import 'package:flutter/material.dart';

/// Throws a copy of something from one widget to another in an arc: the ticked
/// item into the basket. Purely a picture of a change that already happened,
/// so it takes no taps, says nothing, and does not run under Reduce Motion.
abstract final class PortalFlight {
  static const duration = Duration(milliseconds: 560);

  /// [from] is the thrown widget's context; [to] the key it lands on. Does
  /// nothing when either is off screen or gone.
  static void launch(
    BuildContext from, {
    required GlobalKey to,
    required Widget child,
    double endScale = .7,
  }) {
    if (MediaQuery.disableAnimationsOf(from)) return;
    final overlay = Overlay.maybeOf(from, rootOverlay: true);
    final host = overlay?.context.findRenderObject();
    final a = from.findRenderObject(), b = to.currentContext?.findRenderObject();
    if (overlay == null || host is! RenderBox || a is! RenderBox ||
        b is! RenderBox || !a.hasSize || !b.hasSize) {
      return;
    }
    final start = a.localToGlobal(Offset.zero, ancestor: host) & a.size;
    final land = b.localToGlobal(b.size.center(Offset.zero), ancestor: host);
    // The list may have scrolled the target away; aim at the top edge instead.
    final end = Offset(land.dx, land.dy.clamp(72.0, host.size.height));

    // Now, not in the builder: [from] is often a row that goes away mid-flight.
    final themed = InheritedTheme.captureAll(from, child);

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Flight(
        start: start,
        end: end,
        endScale: endScale,
        onLanded: () => entry
          ..remove()
          ..dispose(),
        child: themed,
      ),
    );
    overlay.insert(entry);
  }
}

class _Flight extends StatefulWidget {
  const _Flight({
    required this.start,
    required this.end,
    required this.endScale,
    required this.onLanded,
    required this.child,
  });

  final Rect start;
  final Offset end;
  final double endScale;
  final VoidCallback onLanded;
  final Widget child;

  @override
  State<_Flight> createState() => _FlightState();
}

class _FlightState extends State<_Flight> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: PortalFlight.duration,
  )
    ..forward()
    ..addStatusListener((s) {
      if (s.isCompleted) widget.onLanded();
    });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.start.center, b = widget.end;
    // Peak above the higher end, so it is thrown rather than slid.
    final peak = Offset((a.dx + b.dx) / 2, (a.dy < b.dy ? a.dy : b.dy) - 70);
    return Stack(
      children: [
        AnimatedBuilder(
          animation: _c,
          child: IgnorePointer(child: ExcludeSemantics(child: widget.child)),
          builder: (_, child) {
            final t = Curves.easeInOut.transform(_c.value);
            final p = a * (1 - t) * (1 - t) + peak * 2 * t * (1 - t) + b * t * t;
            // Swells at the top of the arc, shrinks into the target.
            final s = 1 + .5 * 4 * t * (1 - t) + (widget.endScale - 1) * t;
            return Positioned(
              left: p.dx - widget.start.width / 2,
              top: p.dy - widget.start.height / 2,
              width: widget.start.width,
              height: widget.start.height,
              child: Transform.rotate(
                angle: t * 6.283 * (b.dx < a.dx ? -1 : 1),
                child: Transform.scale(scale: s, child: child),
              ),
            );
          },
        ),
      ],
    );
  }
}
