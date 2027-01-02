import 'package:flutter/material.dart';

import '../tokens/design_tokens.dart';
import 'portal_layout_insets.dart';

const _display = 'packages/portal_ui_core/FunnelDisplay';

/// Two shadows, tinted with the page's own ink: a contact line and a soft fall.
/// A grey shadow on a tinted page reads as dirt.
class PortalPlayElevation extends PortalElevation {
  const PortalPlayElevation({this.inkColor = const Color(0xFF10241A)});

  final Color inkColor;

  List<BoxShadow> _fall(Brightness b, double blur, double y, double alpha) => [
        BoxShadow(
          color: inkColor.withValues(alpha: b == Brightness.dark ? .5 : .05),
          blurRadius: 2,
          offset: const Offset(0, 1),
        ),
        BoxShadow(
          color: (b == Brightness.dark ? Colors.black : inkColor)
              .withValues(alpha: b == Brightness.dark ? .4 : alpha),
          blurRadius: blur,
          offset: Offset(0, y),
        ),
      ];

  @override
  List<BoxShadow> soft(Brightness brightness) => _fall(brightness, 24, 8, .06);
  @override
  List<BoxShadow> medium(Brightness brightness) =>
      _fall(brightness, 36, 14, .16);
  @override
  List<BoxShadow> card(Brightness brightness) =>
      _fall(brightness, 32, 12, .07);
}

/// The shared look: Funnel type, 28px surfaces, tinted depth. An app passes
/// this to `buildPortalTheme` with its own scheme, and adds its own story (a
/// motif, its pictures) in its `ui/` package; the numbers here stay the same.
const DesignTokens portalPlayTokens = DesignTokens(
  layout: PortalLayoutInsets(
    pageHorizontal: 16,
    sectionGap: 24,
    listBottomInset: 108,
  ),
  radii: PortalRadii(sm: 12, md: 18, lg: 28, xl: 32),
  typeScale: PortalTypeScale(fontFamily: 'packages/portal_ui_core/FunnelSans'),
  elevation: PortalPlayElevation(),
  textStyles: PortalTextStyles(
    hero: TextStyle(
      fontFamily: _display,
      fontSize: 72,
      fontWeight: FontWeight.w700,
      height: .95,
      letterSpacing: -4,
    ),
    display: TextStyle(
      fontFamily: _display,
      fontSize: 36,
      fontWeight: FontWeight.w700,
      height: 1.1,
      letterSpacing: -1.2,
    ),
    headline: TextStyle(
      fontFamily: _display,
      fontSize: 30,
      fontWeight: FontWeight.w700,
      height: 1.15,
      letterSpacing: -1,
    ),
    title: TextStyle(
      fontFamily: _display,
      fontSize: 24,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: -.6,
    ),
    subtitle: TextStyle(
      fontFamily: _display,
      fontSize: 19,
      fontWeight: FontWeight.w700,
      height: 1.25,
      letterSpacing: -.2,
    ),
    pageTitle: TextStyle(
      fontFamily: _display,
      fontSize: 24,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: -.6,
    ),
    value: TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w600,
      height: 1.25,
    ),
    rowSubtitle: TextStyle(fontSize: 14, height: 1.3),
    caption: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, height: 1.3),
  ),
);
