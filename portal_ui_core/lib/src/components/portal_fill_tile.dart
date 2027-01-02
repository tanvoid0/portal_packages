import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../motion/portal_haptics.dart';
import '../theme/portal_ui_theme.dart';
import 'portal_aura.dart';

/// A tile that fills like a glass: tap for done, tap again to pour it out.
/// [progress] fills part way for a habit counted in goes (3 of 8 glasses).
class PortalFillTile extends StatefulWidget {
  const PortalFillTile({
    super.key,
    required this.title,
    required this.detail,
    required this.progress,
    this.onTap,
    this.height = 104,
  });

  final String title;

  /// State in words ("Done", "3 of 8"): the fill is never the only sign.
  final String detail;
  final double progress;
  final VoidCallback? onTap;
  final double height;

  @override
  State<PortalFillTile> createState() => _PortalFillTileState();
}

class _PortalFillTileState extends State<PortalFillTile>
    with TickerProviderStateMixin {
  late final _level = AnimationController(vsync: this, value: widget.progress);
  late final _slosh = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void didUpdateWidget(PortalFillTile old) {
    super.didUpdateWidget(old);
    if (old.progress == widget.progress) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _level.value = widget.progress;
      return;
    }
    _level.animateTo(
      widget.progress,
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
    );
    // The surface settles after the pour; it does not wave for ever.
    _slosh.forward(from: 0);
  }

  @override
  void dispose() {
    _level.dispose();
    _slosh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final portal = PortalUiTheme.of(context);
    final t = portal.tokens;
    final cs = Theme.of(context).colorScheme;
    final shape = BorderRadius.circular(t.radii.lg);
    Widget words(Color title, Color detail) => Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.textStyles.value.copyWith(color: title)),
              Text(widget.detail,
                  style: t.textStyles.rowSubtitle.copyWith(color: detail)),
            ],
          ),
        );
    return Semantics(
      button: true,
      checked: widget.progress >= 1,
      label: '${widget.title}, ${widget.detail}',
      excludeSemantics: true,
      onTap: widget.onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: portal.card,
          borderRadius: shape,
          boxShadow: t.elevation.card(Theme.of(context).brightness),
        ),
        child: ClipRRect(
          borderRadius: shape,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: widget.onTap == null
                  ? null
                  : () {
                      PortalHaptics.light();
                      widget.onTap!();
                    },
              child: SizedBox(
                height: widget.height,
                width: double.infinity,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_level, _slosh]),
                  // The words are drawn twice, dry and wet, and split along
                  // the waterline, so they stay readable at every level.
                  builder: (_, __) {
                    final clip = _Waterline(_level.value, _slosh.value);
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        words(cs.onSurface, cs.onSurfaceVariant),
                        ClipPath(
                          clipper: clip,
                          child: ColoredBox(
                            color: PortalHeroPanel.toneFor(cs.primary),
                            child: words(Colors.white, Colors.white),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Waterline extends CustomClipper<Path> {
  const _Waterline(this.level, this.slosh);

  final double level, slosh;

  @override
  Path getClip(Size size) {
    if (level <= 0) return Path();
    final amp = level >= 1 && slosh == 0 ? 0.0 : 3 + 6 * (1 - slosh);
    final y = size.height * (1 - level) - (level >= 1 ? amp : 0);
    final path = Path()..moveTo(0, size.height);
    for (var x = 0.0; x <= size.width; x += 4) {
      path.lineTo(
        x,
        y + amp * math.sin(x / size.width * 2 * math.pi + slosh * 12),
      );
    }
    return path
      ..lineTo(size.width, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_Waterline o) => o.level != level || o.slosh != slosh;
}
