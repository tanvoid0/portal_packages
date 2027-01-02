import 'package:flutter/material.dart';

import '../tokens/design_tokens.dart';

/// A figure whose digits roll to their new value. Only the digits that change
/// move. Read out as one number.
class PortalRollingNumber extends StatelessWidget {
  const PortalRollingNumber(this.text, {super.key, required this.style});

  /// Already formatted ("92.5", "£19.40"); anything not a digit stays still.
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final base = DefaultTextStyle.of(context).style.merge(style).copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
          height: 1,
        );
    // Same line metrics for every cell, so the strip of ten divides evenly.
    final strut = StrutStyle.fromTextStyle(base, forceStrutHeight: true);
    Widget glyph(String s) =>
        Text(s, style: base, strutStyle: strut, textAlign: TextAlign.center);
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, ch) in text.split('').indexed)
            if (int.tryParse(ch) case final d?)
              ClipRect(
                key: ValueKey(text.length - i),
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: .1,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: d.toDouble()),
                    duration:
                        still ? Duration.zero : PortalMotion.spatial.duration,
                    curve: PortalMotion.spatial,
                    builder: (_, v, strip) => FractionalTranslation(
                      translation: Offset(0, -v / 10),
                      child: strip,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [for (var n = 0; n < 10; n++) glyph('$n')],
                    ),
                  ),
                ),
              )
            else
              glyph(ch),
        ],
      ),
    );
  }
}
