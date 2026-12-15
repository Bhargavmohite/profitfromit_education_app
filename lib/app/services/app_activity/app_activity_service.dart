import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webinar/common/utils/constants.dart';

/// First-party, best-effort presence telemetry. Never blocks navigation/auth.
/// Stores a random installation identifier, never a hardware ID or auth token.
class AppActivityService with WidgetsBindingObserver {
  AppActivityService._();
  static final instance = AppActivityService._();
  static const _storageKey = 'pfi_activity_installation_v1';
  final navigatorObserver = AppActivityRouteObserver();
  SharedPreferences? _prefs;
  PackageInfo? _package;
  String? _installation;
  String _route = '/splash';
  String _mainTab = 'home';
  bool _foreground = false;
  bool _started = false;
  bool _sending = false;
  bool _dirty = false;
  Timer? _heartbeat;
  Timer? _debounce;
  DateTime? _lastSend;
  DateTime? _retryAfter;
  // Temporary token snapshot for successful registration before explicit logout.
  // Never persisted and never printed. Discard after bounded retry attempts.
  String? _registrationToken;
  String? _rejectedToken;
  int _registrationAttempts = 0;

  Future<void> start() async {
    if (_started || !(Platform.isAndroid || Platform.isIOS)) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _foreground = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed ||
        WidgetsBinding.instance.lifecycleState == null;
    try {
      _prefs = await SharedPreferences.getInstance();
      _package = await PackageInfo.fromPlatform();
      var id = _prefs!.getString(_storageKey);
      if (id == null || !RegExp(r'^[a-f0-9]{64}$').hasMatch(id)) {
        final random = Random.secure();
        id = List.generate(32, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
        await _prefs!.setString(_storageKey, id);
      }
      _installation = id;
      _armHeartbeat();
      _schedule();
    } catch (_) {
      // Telemetry must fail open; no effect on learning, checkout or sign-in.
      stop();
    }
  }

  void stop() {
    if (!_started) return;
    _started = false;
    _foreground = false;
    _heartbeat?.cancel();
    _debounce?.cancel();
    _registrationToken = null;
    WidgetsBinding.instance.removeObserver(this);
  }

  void _armHeartbeat() {
    _heartbeat?.cancel();
    if (_foreground && _started) {
      _heartbeat = Timer.periodic(const Duration(seconds: 45), (_) => _schedule());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _armHeartbeat();
    if (_foreground) {
      _schedule();
    } else {
      _debounce?.cancel();
    }
  }

  void screenChanged(String? route) {
    if (route == null || route == _route) return;
    _route = route;
    _schedule();
  }

  void mainTabChanged(String name) {
    if (_mainTab == name) return;
    _mainTab = name;
    if (_route == '/main') _schedule();
  }

  void authChanged() {
    _rejectedToken = null;
    _schedule();
  }

  void registrationCompleted(String token) {
    if (token.isEmpty) return;
    _registrationToken = token;
    _registrationAttempts = 0;
    _schedule();
  }

  void _schedule() {
    _dirty = true;
    if (!_started || !_foreground || _installation == null || _sending) return;
    _debounce?.cancel();
    final now = DateTime.now();
    var delay = const Duration(milliseconds: 800);
    if (_lastSend != null) {
      final left = const Duration(seconds: 2) - now.difference(_lastSend!);
      if (left > delay) delay = left;
    }
    if (_retryAfter != null && _retryAfter!.difference(now) > delay) {
      delay = _retryAfter!.difference(now);
    }
    _debounce = Timer(delay, _send);
  }

  Future<void> _send() async {
    if (!_started || !_foreground || _sending || !_dirty || _installation == null) return;
    _sending = true;
    _dirty = false;
    _lastSend = DateTime.now();
    final registration = _registrationToken;
    final storedToken = _prefs?.getString('access_token') ?? '';
    final token = registration ?? (storedToken == _rejectedToken ? '' : storedToken);
    final screen = _route == '/main' ? _mainTab : _route;
    final client = http.Client();
    try {
      final result = await client.post(
        Uri.parse('${Constants.baseUrl}app-activity/ping'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'x-api-key': Constants.apiKey,
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'installation': _installation,
          'platform': Platform.isAndroid ? 'android' : 'ios',
          'version': _package!.version,
          'build': int.tryParse(_package!.buildNumber) ?? 0,
          'screen': screen,
          'event': registration != null ? 'registration_completed' : 'presence',
        }),
      ).timeout(const Duration(seconds: 8));
      final ok = result.statusCode == 200 && jsonDecode(result.body)['success'] == true;
      if (!ok) {
        if (result.statusCode == 401 && token.isNotEmpty) {
          if (registration != null && _registrationToken == registration) {
            _registrationToken = null;
          }
          // Only telemetry treats a rejected token as anonymous. Do not change login state.
          if (storedToken == token) _rejectedToken = token;
          _retryAfter = null;
          _dirty = true;
        } else {
          throw StateError('Presence unavailable');
        }
      } else {
        _retryAfter = null;
        if (registration != null && _registrationToken == registration) {
          _registrationToken = null;
          // Sync actual current login state after the registration snapshot.
          _dirty = true;
        }
      }
    } catch (_) {
      _retryAfter = DateTime.now().add(const Duration(seconds: 45));
      if (registration != null && _registrationToken == registration) {
        _registrationAttempts++;
        if (_registrationAttempts >= 3) _registrationToken = null;
      }
      // Next heartbeat or navigation retries; no fast retry loop.
      _dirty = true;
    } finally {
      client.close();
      _sending = false;
      if (_dirty) _schedule();
    }
  }
}

/// Only track static route names. Route arguments and arbitrary deep links
/// may contain sensitive information and are never sent.
class AppActivityRouteObserver extends NavigatorObserver {
  static const _allowed = <String>{
    '/main','/splash','/intro','/login','/register','/verify-code','/forget-password','/reset-password','/single-course','/learning-page','/single-content','/quiz','/quiz-info','/quizzes','/cart','/checkout','/web_checkout_v2','/payment-status','/live-dashboard','/live-market','/q1-fy27','/dashboard','/profile','/notification','/details-blog','/blog_webview','/filter-caregory','/event_page','/course-overview','/certificates','/certificates-details','/assignments','/assignment-history','/assignment-overview','/submissions','/favorites','/financial','/subscriptions','/meetings','/meeting-details','/support-message','/conversation','/user-profile','/wealth-calculators','/productsPage','/suggested-search-page','/result-search-page','/pdf-viewer','/web-view','/offline-list-course','/offline-single-content','/offline-single-course','/internet-connection','/maintenance','/ip-empty-state','/answers-question','/search-forum','/comments','/comment-details','/bank-accounts','/certificate-students','/reward-points',
  };
  final List<Route<dynamic>> _pages = [];
  void _publish() {
    final name = _pages.isEmpty ? null : _pages.last.settings.name;
    AppActivityService.instance.screenChanged(name == '/' ? '/splash' : (_allowed.contains(name) ? name : 'other'));
  }
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) { _pages.add(route); _publish(); }
  }
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_pages.remove(route)) _publish();
  }
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_pages.remove(route)) _publish();
  }
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _pages.indexOf(oldRoute);
    if (index >= 0) {
      if (newRoute is PageRoute) { _pages[index] = newRoute; } else { _pages.removeAt(index); }
    } else if (newRoute is PageRoute) { _pages.add(newRoute); }
    _publish();
  }
}
