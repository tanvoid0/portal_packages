import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portal_ui_core/portal_ui_core.dart';

final _theme = buildPortalTheme(
    brightness: Brightness.light, tokens: portalPlayTokens);

Widget _host(Widget child, {bool still = false}) => MaterialApp(
      theme: _theme,
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: still),
        child: app!,
      ),
      home: Scaffold(body: Center(child: SizedBox(width: 360, child: child))),
    );

void main() {
  testWidgets('ruler: a drag steps the value and settles on a step', (t) async {
    var v = 80.0;
    final seen = <double>[];
    await t.pumpWidget(StatefulBuilder(
      builder: (_, set) => _host(PortalRuler(
        value: v,
        min: 20,
        max: 140,
        step: 2.5,
        semanticLabel: 'Weight',
        onChanged: (n) => set(() => seen.add(v = n)),
      )),
    ));
    await t.timedDrag(find.byType(PortalRuler), const Offset(-76, 0),
        const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(v, greaterThan(80));
    expect(seen.every((n) => (n / 2.5) % 1 == 0), isTrue);
    await t.timedDrag(find.byType(PortalRuler), const Offset(4000, 0),
        const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(v, 20);
  });

  testWidgets('ruler: works without a drag', (t) async {
    final handle = t.ensureSemantics();
    var v = 80.0;
    await t.pumpWidget(_host(PortalRuler(
        value: v, min: 20, max: 140, step: 2.5, semanticLabel: 'Weight',
        onChanged: (n) => v = n)));
    final node = t.getSemantics(find.bySemanticsLabel('Weight'));
    expect(node.value, '80');
    expect(node.increasedValue, '82.5');
    t.binding.performSemanticsAction(SemanticsActionEvent(
        type: SemanticsAction.increase, nodeId: node.id, viewId: t.view.viewId));
    expect(v, 82.5);
    handle.dispose();
  });

  testWidgets('check dot is a named checkbox with a 48 target', (t) async {
    bool? got;
    await t.pumpWidget(_host(Center(
        child: PortalCheckDot(
            checked: false, label: 'Mark done', onChanged: (v) => got = v))));
    expect(t.getSize(find.byType(PortalCheckDot)), const Size(48, 48));
    await t.tap(find.byTooltip('Mark done'));
    expect(got, isTrue);
  });

  testWidgets('rolling number reads as one figure', (t) async {
    await t.pumpWidget(_host(const PortalRollingNumber('92.5',
        style: TextStyle(fontSize: 40))));
    expect(find.bySemanticsLabel('92.5'), findsOneWidget);
  });

  testWidgets('Reduce Motion: a change lands in one frame', (t) async {
    Widget at(double p) => _host(
        PortalFillTile(title: 'Read', detail: '$p', progress: p, onTap: () {}),
        still: true);
    await t.pumpWidget(at(0));
    await t.pumpWidget(at(1));
    await t.pump();
    expect(t.hasRunningAnimations, isFalse);
  });

  test('white on a hero panel clears 4.5:1 for any accent', () {
    for (final c in [Colors.yellow, Colors.lime, const Color(0xFF6FD69A), const Color(0xFF1F7A4A)]) {
      final lit = Color.lerp(PortalHeroPanel.toneFor(c), Colors.white, .10)!;
      expect(1.05 / (lit.computeLuminance() + .05), greaterThanOrEqualTo(4.5));
    }
  });

  testWidgets('a flight survives its row leaving the list', (tester) async {
    final basket = GlobalKey(), row = GlobalKey();
    Widget page({required bool listed}) => MaterialApp(
      home: Column(
        children: [
          SizedBox(key: basket, width: 40, height: 40),
          if (listed) SizedBox(key: row, width: 40, height: 40),
        ],
      ),
    );
    await tester.pumpWidget(page(listed: true));
    PortalFlight.launch(
      row.currentContext!,
      to: basket,
      child: const Text('milk', textDirection: TextDirection.ltr),
    );
    await tester.pump();
    // The row goes, then a second throw rebuilds the one still flying.
    await tester.pumpWidget(page(listed: false));
    PortalFlight.launch(
      basket.currentContext!,
      to: basket,
      child: const Text('eggs', textDirection: TextDirection.ltr),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(find.text('milk'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('milk'), findsNothing);
  });
}
