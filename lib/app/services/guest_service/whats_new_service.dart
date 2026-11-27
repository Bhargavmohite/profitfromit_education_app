import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:webinar/app/models/whats_new_model.dart';
import 'package:webinar/common/utils/constants.dart';

class WhatsNewService {
  WhatsNewService._();

  static const String _seenKey = 'whats_new_last_seen_install';

  /// Disabled by default for `flutter run` (debug only). Disable temporarily
  /// with --dart-define=WHATS_NEW_PREVIEW_EVERY_RUN=true.
  /// Production/profile builds always retain once-per-installed-version logic.
  static const bool _previewRequested = bool.fromEnvironment(
    'WHATS_NEW_PREVIEW_EVERY_RUN',
    defaultValue: false,
  );
  static bool get previewOnEveryDebugLaunch => kDebugMode && _previewRequested;

  /// Debug-only fallback: use published reels, legacy video cards, or a
  /// sample announcement from the existing Laravel fallback feed.
  static WhatsNewRelease? forStartup(
      WhatsNewRelease? release, PackageInfo info) {
    if (!previewOnEveryDebugLaunch) return release;
    final cards = release?.cards ?? const <WhatsNewCard>[];
    final reels = release?.reels ?? const <WhatsNewCard>[];
    final videoCards = cards.where((card) => card.hasVideo).toList();
    const sample = WhatsNewCard(
      id: 'debug-preview',
      icon: 'auto_awesome',
      title: 'Discover what’s new',
      subtitle: 'Preview the update announcement and explore new features.',
      videoUrl: 'https://vimeo.com/1244135104',
      ctaLabel: 'Explore App',
      ctaAction: 'home',
      tag: 'PREVIEW',
    );
    debugPrint(
        'Whats New debug preview: published reels=${reels.length}, legacy videos=${videoCards.length}');
    return WhatsNewRelease(
      enabled: true,
      version: info.version,
      title: release?.title ?? "What's New",
      subtitle: release?.subtitle ?? '',
      publishedAt: release?.publishedAt ?? '',
      cards: cards.isEmpty ? const [sample] : cards,
      reels: reels.isNotEmpty
          ? reels
          : (videoCards.isNotEmpty ? videoCards : const [sample]),
    );
  }

  /// Version from the *installed application*, not a hardcoded Dart constant.
  static Future<PackageInfo> installedPackage() => PackageInfo.fromPlatform();

  /// Safely load release notes. An unavailable backend must not interrupt
  /// app startup or trigger an unhandled Future error in FutureBuilder.
  /// null means the release feed could not be loaded.
  static String? lastError;
  static String? lastRevision;
  static DateTime? lastSuccessfulFetch;

  static Future<WhatsNewRelease?> fetch() async {
    lastError = null;
    try {
      // A unique query value prevents intermediary caches from returning
      // yesterday's release notes after an edit in Laravel.
      final endpoint = Uri.parse('${Constants.baseUrl}whats-new');
      final url = endpoint.replace(queryParameters: {
        ...endpoint.queryParameters,
        '_refresh': DateTime.now().millisecondsSinceEpoch.toString(),
      });
      final response = await http.get(
        url,
        headers: {
          'x-api-key': Constants.apiKey,
          'Accept': 'application/json',
          'Cache-Control': 'no-cache, no-store',
          'Pragma': 'no-cache',
        },
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode != 200) {
        lastError = 'Server returned HTTP ${response.statusCode}.';
        if (kDebugMode) {
          debugPrint("What's New API HTTP ${response.statusCode}: ${url.path}");
        }
        return null;
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map ||
          decoded['success'] != true ||
          decoded['data'] is! Map) {
        lastError = 'Unexpected response from release-notes API.';
        debugPrint("What's New: $lastError");
        return null;
      }

      final release = WhatsNewRelease.fromJson(
        Map<String, dynamic>.from(decoded['data'] as Map),
      );
      lastRevision = (decoded['revision'] ?? '').toString();
      lastSuccessfulFetch = DateTime.now();
      if (kDebugMode) {
        debugPrint("What's New API OK: version=${release.version}, "
            'cards=${release.cards.length}, revision=$lastRevision');
      }
      return release;
    } on TimeoutException {
      lastError = 'Connection timed out.';
    } on FormatException {
      lastError = 'Release-notes API returned invalid JSON.';
    } catch (error) {
      // Avoid logging the request headers, API key, or server response body.
      lastError = 'Could not connect to release-notes API.';
      debugPrint("What's New request failed: ${error.runtimeType}");
    }
    debugPrint("What's New: $lastError");
    return null;
  }

  /// A unique installed build is shown once. A new build triggers a fresh check.
  static String installedKey(PackageInfo info) =>
      '${info.packageName}:${info.version}+${info.buildNumber}';

  static Future<bool> hasSeen(PackageInfo info) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_seenKey) == installedKey(info);
  }

  static Future<bool> shouldShow(
      WhatsNewRelease release, PackageInfo info) async {
    if (!release.enabled || release.reels.isEmpty) return false;
    // Debug preview can display any active published release repeatedly.
    // Production continues enforcing the installed app version and seen key.
    if (previewOnEveryDebugLaunch) return true;
    if (release.version != info.version) return false;
    return !(await hasSeen(info));
  }

  static Future<void> markSeen(PackageInfo info) async {
    if (previewOnEveryDebugLaunch) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_seenKey, installedKey(info));
    debugPrint('Whats New acknowledged for ${installedKey(info)}');
  }
}
