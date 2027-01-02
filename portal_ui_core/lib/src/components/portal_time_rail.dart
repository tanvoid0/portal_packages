import 'package:flutter/material.dart';

import '../theme/portal_ui_theme.dart';
import '../tokens/design_tokens.dart';
import 'portal_check_dot.dart';

/// One stop on a [PortalTimeRail]. [length] is drawn: a longer job is a longer
/// bar.
@immutable
class PortalTimeRailEntry {
  const PortalTimeRailEntry({
    required this.time,
    required this.title,
    required this.length,
    required this.detail,
    this.done = false,
    this.onChanged,
    this.onTap,
  });

  final String time;
  final String title;
  final Duration length;
  final String detail;
  final bool done;
  final ValueChanged<bool>? onChanged;
  final VoidCallback? onTap;
}

/// Today's timed jobs down one line. The next one still to do is solid; the
/// solid mark steps down the rail as jobs are ticked.
class PortalTimeRail extends StatelessWidget {
  const PortalTimeRail({super.key, required this.entries});

  final List<PortalTimeRailEntry> entries;

  @override
  Widget build(BuildContext context) {
    final portal = PortalUiTheme.of(context);
    final t = portal.tokens;
    final cs = Theme.of(context).colorScheme;
    final next = entries.indexWhere((e) => !e.done);
    final still = MediaQuery.disableAnimationsOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: portal.card,
        borderRadius: BorderRadius.circular(t.radii.lg),
        boxShadow: t.elevation.card(Theme.of(context).brightness),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(t.radii.lg),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (final (i, e) in entries.indexed)
              InkWell(
                onTap: e.onTap,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 72,
                        child: Center(
                          child: Text(
                            e.time,
                            style: t.textStyles.numeric(
                              t.textStyles.label
                                  .copyWith(color: cs.onSurfaceVariant),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 18,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned(
                              top: i == 0 ? 34 : 0,
                              bottom: i == entries.length - 1 ? 34 : 0,
                              width: 2,
                              child: ColoredBox(color: cs.primaryContainer),
                            ),
                            AnimatedContainer(
                              duration: still ? Duration.zero : t.motion.medium,
                              curve: PortalMotion.effects,
                              width: i == next ? 12 : 8,
                              // 10 min and 2 h must both fit a 68px row.
                              height: (12 + e.length.inMinutes * .45)
                                  .clamp(14.0, 48.0),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                color: i == next
                                    ? cs.primary
                                    : Color.lerp(cs.primaryContainer,
                                        cs.primary, e.done ? .15 : .5),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                e.title,
                                style: t.textStyles.value.copyWith(
                                  color: e.done
                                      ? cs.onSurfaceVariant
                                      : cs.onSurface,
                                  decoration: e.done
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              Text(
                                e.detail,
                                style: t.textStyles.rowSubtitle
                                    .copyWith(color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Center(
                        child: PortalCheckDot(
                          checked: e.done,
                          label: e.done
                              ? 'Mark ${e.title} as not done'
                              : 'Mark ${e.title} as done',
                          onChanged: e.onChanged,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
