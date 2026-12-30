import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stores only actual duration metadata obtained from the existing players.
/// No network requests, playback position, credentials or raw video URLs.
class VideoDuration {
  static const _prefix = 'pfi_video_duration_v2:';
  static final Map<String, int> _known = {};
  static Future<void>? _loading;

  static String? regularKey(int? id, int? createdAt) =>
      id == null || id <= 0 ? null : 'file:$id:${createdAt ?? 0}';

  static String? certifiedKey(dynamic id, dynamic video) {
    final identity = id?.toString().trim() ?? '';
    final source = video?.toString().trim() ?? '';
    if (identity.isEmpty || source.isEmpty) return null;
    return 'certified:$identity:${sha256.convert(utf8.encode(source))}';
  }

  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in prefs.getKeys()) {
        if (!key.startsWith(_prefix)) continue;
        final seconds = parse(prefs.get(key));
        if (seconds != null) {
          _known.putIfAbsent(key.substring(_prefix.length), () => seconds);
        }
      }
    } catch (_) {
      // Duration caching must never prevent a course from opening.
    }
  }

  static void remember(String? key, int seconds) {
    if (key == null || seconds <= 0 || _known[key] == seconds) return;
    _known[key] = seconds;
    unawaited(_persist(key));
  }

  static Future<void> _persist(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final seconds = _known[key];
      if (seconds != null) await prefs.setInt('$_prefix$key', seconds);
    } catch (_) {
      // The in-memory value still works during this session.
    }
  }

  static int? resolve(String? key, dynamic apiSeconds) =>
      (key == null ? null : _known[key]) ?? parse(apiSeconds);

  static int? parse(dynamic value) {
    final seconds = int.tryParse(value?.toString() ?? '');
    return seconds != null && seconds > 0 ? seconds : null;
  }

  static String format(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remainder = seconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = remainder.toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
  }

  static String? summary(Iterable<int?> durations) {
    final values = durations.toList();
    if (values.isEmpty) return null;
    final known = values.whereType<int>().where((s) => s > 0).toList();
    final count = '${values.length} ${values.length == 1 ? 'video' : 'videos'}';
    if (known.isEmpty) return count;
    final total = format(known.fold<int>(0, (sum, seconds) => sum + seconds));
    return known.length == values.length
        ? '$count · Total video duration $total'
        : '$count · Known duration $total (${known.length}/${values.length})';
  }
}
