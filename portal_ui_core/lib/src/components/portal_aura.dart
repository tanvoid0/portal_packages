import 'package:flutter/material.dart';

/// A pool of the app's own light behind the top of a page. Paints the page
/// tone too, so the `Scaffold` above it should be transparent.
class PortalAura extends StatelessWidget {
  const PortalAura({super.key, required this.child, this.lightColor});

  final Widget child;

  /// Defaults to the scheme's primary.
  final Color? lightColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final light = lightColor ?? theme.colorScheme.primary;
    return ColoredBox(
      color: theme.scaffoldBackgroundColor,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -1.12),
            radius: .85,
            colors: [
              light.withValues(alpha: dark ? .26 : .30),
              light.withValues(alpha: 0),
            ],
          ),
        ),
        child: child,
      ),
    );
  }
}

/// The one emphasised surface on a screen: the accent, lit from the top left,
/// with a shadow of its own colour. Its text and icons are white in both
/// modes, so the panel darkens a light dark-mode accent before painting it.
class PortalHeroPanel extends StatelessWidget {
  const PortalHeroPanel({
    super.key,
    required this.child,
    this.accentColor,
    this.radius = 32,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final Color? accentColor;
  final double radius;
  final EdgeInsetsGeometry padding;

  /// The panel's middle tone: [accent] itself, darkened until white text on
  /// its lit corner clears 4.5:1.
  static Color toneFor(Color accent) {
    var c = accent;
    while (1.05 / (_lit(c).computeLuminance() + .05) < 4.5) {
      c = Color.lerp(c, Colors.black, .06)!;
    }
    return c;
  }

  static Color _lit(Color c) => Color.lerp(c, Colors.white, .10)!;

  @override
  Widget build(BuildContext context) {
    final tone =
        toneFor(accentColor ?? Theme.of(context).colorScheme.primary);
    final shape = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: [
          BoxShadow(
            color: tone.withValues(alpha: .32),
            blurRadius: 34,
            offset: const Offset(0, 16),
          ),
        ],
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_lit(tone), tone, Color.lerp(tone, Colors.black, .26)!],
          stops: const [0, .5, 1],
        ),
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: Material(
          type: MaterialType.transparency,
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            child: IconTheme.merge(
              data: const IconThemeData(color: Colors.white),
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ),
    );
  }
}
