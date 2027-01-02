import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:portal_platform/portal_platform.dart';
import 'package:portal_ui_core/portal_ui_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('a top inset the hub strip took is not applied again', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('module_chrome_inset');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dir.path,
    );
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(GetStorage.init);
    Get.reset();
    addTearDown(Get.reset);
    Get.put(
      const AppConfig(
        apiBaseUrl: '',
        routeLoggedIn: '/home',
        routeLoggedOut: '/home',
      ),
    );
    Get.put(PortalThemeController());
    Get.put(
      DeviceSecurityController(
        preferences: DeviceSecurityPreferences(GetStorage()),
        service: DeviceSecurityService(),
      ),
    );
    tester.view.padding = const FakeViewPadding(top: 90);
    addTearDown(tester.view.reset);

    const strip = 50.0;
    final module = PortalAppModule(
      slug: 'demo',
      title: 'Demo',
      icon: Icons.star,
      identity: const PortalAppIdentity(
        icon: Icons.star,
        name: 'Demo',
        tagline: 'Demo',
      ),
      lightTheme: (_) => ThemeData.light(),
      darkTheme: (_) => ThemeData.dark(),
      routeLoggedIn: '/home',
      routeLoggedOut: '/home',
      pages: [
        GetPage(
          name: '/home',
          page: () =>
              const Align(alignment: Alignment.topLeft, child: Text('page')),
        ),
      ],
      startup: const [],
    );
    await tester.pumpWidget(
      portalAppView(
        module,
        wrapContent: (context, content) => Column(
          children: [
            const SafeArea(bottom: false, child: SizedBox(height: strip)),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: content,
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));

    final inset = 90 / tester.view.devicePixelRatio;
    expect(tester.getTopLeft(find.text('page')).dy, inset + strip);
  });
}
