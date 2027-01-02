import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:portal_platform/portal_platform.dart';

class _Links implements AppLinks {
  _Links({this.initial});

  final Uri? initial;
  final stream = StreamController<Uri>.broadcast();

  @override
  Future<Uri?> getInitialLink() async => initial;

  @override
  Stream<Uri> get uriLinkStream => stream.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

/// Records what would be navigated to, without an account or routes.
class _Service extends DeepLinkService {
  _Service(_Links links) : super(appLinks: links);

  final handled = <Uri>[];

  @override
  Future<void> handleUri(Uri uri) async => handled.add(uri);
}

/// The launcher is a plain MaterialApp; a module brings the navigator Get uses.
const _launcher = MaterialApp(home: SizedBox());
const _module = GetMaterialApp(home: SizedBox());

final _ask = Uri.parse('portal-assistant://ask?q=hello');
final _gym = Uri.parse('portal-gym://ai?q=hi');

void main() {
  tearDown(Get.reset);

  testWidgets('a link that started the hub reaches the module once', (
    tester,
  ) async {
    final links = _Links(initial: _ask);
    final service = _Service(links)..skipLaunchLink();
    await tester.pumpWidget(_launcher);

    DeepLinkService.seedLaunchLink(_ask);
    unawaited(service.attach());
    await tester.pump();
    expect(service.handled, isEmpty, reason: 'no navigator yet');
    expect(service.isAttached, isFalse);

    await tester.pumpWidget(_module);
    await tester.pumpAndSettle();
    expect(service.handled, [_ask]);
    expect(service.isAttached, isTrue);
  });

  testWidgets('a standalone app still opens on its launch link', (
    tester,
  ) async {
    final service = _Service(_Links(initial: _gym));
    await tester.pumpWidget(_module);
    await service.attach();
    expect(service.handled, [_gym]);
  });

  testWidgets('overlapping attaches leave one listener, which detach ends', (
    tester,
  ) async {
    final links = _Links();
    final service = _Service(links);
    await tester.pumpWidget(_module);

    await Future.wait([service.attach(), service.attach()]);
    links.stream.add(_gym);
    await tester.pump();
    expect(service.handled, [_gym]);

    service.detach();
    links.stream.add(_gym);
    await tester.pump();
    expect(service.handled, [_gym]);
    expect(links.stream.hasListener, isFalse);
  });

  testWidgets('switching module mid-start delivers only the newest link', (
    tester,
  ) async {
    final service = _Service(_Links());
    await tester.pumpWidget(_launcher);

    DeepLinkService.seedLaunchLink(_gym);
    unawaited(service.attach());
    await tester.pump();

    service.detach();
    DeepLinkService.seedLaunchLink(_ask);
    unawaited(service.attach());
    await tester.pumpWidget(_module);
    await tester.pumpAndSettle();
    expect(service.handled, [_ask]);
  });
}
