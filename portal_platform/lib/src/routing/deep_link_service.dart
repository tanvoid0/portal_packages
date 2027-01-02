import 'dart:async';
import 'dart:developer' as developer;

import 'package:app_links/app_links.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../config/app_config.dart';
import '../services/api_client.dart';
import 'deep_link_registry.dart';
import 'deep_link_routes.dart';
import 'portal_navigation.dart';

/// Subscribes to app / universal links and navigates via [PortalNavigation].
class DeepLinkService extends GetxService {
  DeepLinkService({AppLinks? appLinks}) : _appLinks = appLinks ?? AppLinks();

  final AppLinks _appLinks;
  StreamSubscription<Uri>? _subscription;
  bool _initialConsumed = false;

  Uri? _pendingWhileLoggedOut;

  /// A link the super app resolved to THIS module before the module's own
  /// links attached. The hub seeds it with [seedLaunchLink]; the next [attach]
  /// consumes it once the navigator exists. This carries the warm "switch
  /// module, then open the deep path" step that [AppLinks.getInitialLink]
  /// (launch-time only) cannot. Standalone it is never set, so nothing changes.
  static Uri? _seededLaunch;

  static void seedLaunchLink(Uri uri) => _seededLaunch = uri;

  static Uri? _takeSeededLaunch() {
    final uri = _seededLaunch;
    _seededLaunch = null;
    return uri;
  }

  /// Counts [attach] and [detach] calls, so an attach still waiting for a
  /// navigator can tell that a later one replaced it.
  int _attachRun = 0;

  /// Whether later links reach [handleUri]. False until [attach] is done.
  bool get isAttached => _subscription != null;

  /// Leaves the link the app was launched with to the host. The super app
  /// reads it itself to pick a module, then seeds it with [seedLaunchLink].
  void skipLaunchLink() => _initialConsumed = true;

  /// Stops taking links until the next [attach], and ends one in progress. The
  /// super app calls it on a module switch: this service outlives the module,
  /// and would resolve the next module's link against the last one's routes.
  void detach() {
    _attachRun++;
    unawaited(_subscription?.cancel());
    _subscription = null;
  }

  @override
  void onClose() {
    detach();
    super.onClose();
  }

  /// Call once after the first frame (e.g. from the root app widget).
  Future<void> attach() async {
    final run = ++_attachRun;
    if (!_initialConsumed) {
      _initialConsumed = true;
      final initial = await _appLinks.getInitialLink();
      if (initial != null) {
        await _awaitNavigator();
        await handleUri(initial);
      }
    }

    // A link the hub resolved to this module: deliver it once the navigator
    // exists. Taken only after the wait, so a newer link seeded meanwhile wins
    // and an attach that was replaced leaves it for the one that replaced it.
    while (_seededLaunch != null) {
      await _awaitNavigator();
      if (run != _attachRun) return;
      final seeded = _takeSeededLaunch();
      if (seeded != null) await handleUri(seeded);
    }

    if (run != _attachRun) return;
    unawaited(_subscription?.cancel());
    _subscription = _appLinks.uriLinkStream.listen(
      (uri) => unawaited(handleUri(uri)),
      onError: (Object e, StackTrace st) {
        developer.log(
          'Deep link stream error',
          name: 'DeepLinkService',
          error: e,
          stackTrace: st,
        );
      },
    );
  }

  /// Blocks until there is a router to navigate with.
  ///
  /// Bootstrap schedules [attach] in a post-frame callback, but the startup
  /// gate draws its own frames from a plain MaterialApp while it works -- so
  /// that callback fires several frames before GetMaterialApp exists. Get's
  /// contextless navigation throws in that window, and [attach] is started
  /// unawaited, so the throw is swallowed: a cold deep link silently opened
  /// the app on its normal route instead. Bounded at 120 frames (~2s at 60Hz)
  /// so an app that never builds a router cannot hang here.
  ///
  /// Called only once there is a launch link to deliver. `endOfFrame` never
  /// completes unless something is driving frames, so waiting unconditionally
  /// in [attach] hangs any widget test that calls it without pumping.
  Future<void> _awaitNavigator() async {
    for (var i = 0; i < 120 && Get.key.currentContext == null; i++) {
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  /// After login / register success: navigate to pending target or [fallback].
  Future<void> navigatePostAuth({required String fallback}) async {
    final pending = _takePending();
    if (pending != null) {
      final path = pathFromDeepLinkUri(pending);
      final resolution = DeepLinkRegistry.resolve(
        path,
        queryParameters: pending.queryParameters,
      );
      if (resolution != null && !resolution.isPublic) {
        _navigateTo(resolution);
        return;
      }
    }
    _goAll(fallback);
  }

  void _goAll(String path, {Object? extra}) {
    PortalNavigation.require.go(path, extra: extra);
  }

  Uri? _takePending() {
    final p = _pendingWhileLoggedOut;
    _pendingWhileLoggedOut = null;
    return p;
  }

  /// Clears any stored pending link (e.g. after logout).
  void clearPending() => _pendingWhileLoggedOut = null;

  Future<void> handleUri(Uri uri) async {
    if (!deepLinkUriIsAllowed(uri)) {
      developer.log(
        'Ignored deep link (scheme/host): $uri',
        name: 'DeepLinkService',
      );
      return;
    }

    final path = pathFromDeepLinkUri(uri);
    final resolution = DeepLinkRegistry.resolve(
      path,
      queryParameters: uri.queryParameters,
    );
    if (resolution == null) {
      developer.log('Unknown deep link path: $path', name: 'DeepLinkService');
      return;
    }

    final api = Get.find<ApiClient>();
    final loggedIn = await api.isLoggedIn();
    final config = Get.find<AppConfig>();

    final current = PortalNavigation.require.currentPath;

    if (resolution.isPublic) {
      // A public link (login) means "go where this session belongs". Skip it
      // when that is already the route on screen: re-navigating tears the page
      // down and rebuilds it without its binding.
      _goAllUnlessThere(
        loggedIn ? config.routeLoggedIn : config.routeLoggedOut,
        current,
      );
      return;
    }

    if (!loggedIn) {
      _pendingWhileLoggedOut = uri;
      _goAllUnlessThere(config.routeLoggedOut, current);
      return;
    }

    if (resolution.routePath == current && resolution.extra == null) {
      return;
    }
    _navigateTo(resolution);
  }

  void _goAllUnlessThere(String path, String? current) {
    if (path == current) return;
    _goAll(path);
  }

  void _navigateTo(DeepLinkResolution resolution) {
    _goAll(resolution.routePath, extra: resolution.extra);
  }
}

/// The raw launch links, read before any module's own [DeepLinkService]
/// attaches. Only the super app (`apps/portal_hub`) needs this: it reads the
/// `portal-<slug>://` scheme to pick which module a link belongs to, opens that
/// module, and seeds the link with [DeepLinkService.seedLaunchLink] so the
/// module navigates to it once attached. A standalone app never uses this — its
/// own [DeepLinkService] handles links directly, and the hub keeps `app_links`
/// out of its own pubspec by going through here.
class PortalLaunchLinks {
  PortalLaunchLinks({AppLinks? appLinks}) : _appLinks = appLinks ?? AppLinks();

  final AppLinks _appLinks;

  /// The link the app was launched with, if any (cold start).
  Future<Uri?> initial() => _appLinks.getInitialLink();

  /// Links that arrive while the app is already running (warm).
  Stream<Uri> get stream => _appLinks.uriLinkStream;
}
