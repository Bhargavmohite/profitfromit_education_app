import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webinar/app/providers/user_provider.dart';
import 'package:webinar/locator.dart';
import 'package:flutter/material.dart';
import 'package:vimeo_video_player/vimeo_video_player.dart';
import 'package:webinar/common/common.dart';

class VimeoVideoPlayerWidget extends StatefulWidget {
  final String url;
  final bool fillParent;
  final double aspectRatio;
  final bool showControls;
  final String? resumeKey;

  const VimeoVideoPlayerWidget(
    this.url, {
    super.key,
    this.fillParent = false,
    this.aspectRatio = 16 / 9,
    this.showControls = true,
    this.resumeKey,
  });

  @override
  State<VimeoVideoPlayerWidget> createState() => _VimeoVideoPlayerWidgetState();
}

class _VimeoVideoPlayerWidgetState extends State<VimeoVideoPlayerWidget> {
  InAppWebViewController? _controller;
  SharedPreferences? _prefs;
  String? _storageKey;
  double _position = 0, _duration = 0;
  double? _drag;
  bool _ready = false;
  bool _seeking = false;
  DateTime? _lastSave;
  bool get _enabled => widget.resumeKey != null && widget.showControls;

  @override
  void initState() {
    super.initState();
    final user = locator<UserProvider>().profile?.id;
    if (_enabled && user != null) {
      _storageKey = 'vimeo_resume_v1:$user:${widget.resumeKey}:${_extractVideoId(widget.url)}';
    }
  }

  void _save({bool force = false}) {
    final key = _storageKey;
    final prefs = _prefs;
    if (key == null || prefs == null || !_ready) return;
    final now = DateTime.now();
    if (!force && _lastSave != null && now.difference(_lastSave!).inSeconds < 3) return;
    _lastSave = now;
    unawaited(prefs.setDouble(key, _position).then<void>((_) {}).catchError((Object _) {}));
  }

  Future<void> _attach(InAppWebViewController controller) async {
    if (!_enabled || !mounted) return;
    _prefs ??= await SharedPreferences.getInstance();
    if (!mounted || controller != _controller) return;
    final saved = _storageKey == null ? 0.0 : (_prefs!.getDouble(_storageKey!) ?? 0.0);
    try {
      await controller.evaluateJavascript(source: _bridge.replaceFirst('__RESUME__', saved.isFinite && saved > 0 ? saved.toString() : '0'));
    } catch (_) { /* Vimeo's own controls remain available. */ }
  }

  void _receive(List<dynamic> args) {
    if (!mounted || args.isEmpty || args.first is! Map) return;
    final data = args.first as Map;
    final seconds = data['seconds'];
    final duration = data['duration'];
    if (seconds is! num || duration is! num || !seconds.isFinite || !duration.isFinite || duration <= 0) return;
    setState(() {
      _ready = true;
      _duration = duration.toDouble();
      _position = data['event'] == 'ended' ? 0 : seconds.toDouble().clamp(0.0, _duration).toDouble();
    });
    _save(force: data['event'] != 'timeupdate');
  }

  Future<void> _seek(double value) async {
    final controller = _controller;
    if (controller == null || !_ready || _seeking) return;
    setState(() { _seeking = true; _drag = value; });
    try {
      await controller.evaluateJavascript(source: 'window.pfiVimeoSeek && window.pfiVimeoSeek($value);');
      await Future<void>.delayed(const Duration(milliseconds: 700));
    } catch (_) {
      // Do not overwrite saved position when a seek fails.
    } finally {
      if (mounted) setState(() { _seeking = false; _drag = null; });
    }
  }

  @override
  void dispose() {
    _save(force: true);
    super.dispose();
  }

  static const String _bridge = r"""
(function () {
  if (window.pfiVimeoAttached || window.pfiVimeoAttaching) return;
  window.pfiVimeoAttaching = true;
  const resume = __RESUME__;
  function start(attempt) {
    const frame = document.querySelector('iframe[src*="player.vimeo.com"]');
    if (!frame || !window.Vimeo || !window.Vimeo.Player) {
      if (attempt < 40) setTimeout(function(){start(attempt + 1);}, 250);
      else window.pfiVimeoAttaching = false;
      return;
    }
    const player = new Vimeo.Player(frame);
    let duration = 0;
    function send(event, seconds) {
      if (window.flutter_inappwebview && duration > 0)
        window.flutter_inappwebview.callHandler('pfiVimeoProgress', {event:event, seconds:seconds, duration:duration});
    }
    player.ready().then(function(){return player.getDuration();}).then(async function(d){
      duration = d;
      if (resume > 0 && resume < d - 2) {
        try { await player.setCurrentTime(resume); } catch (_) {}
      }
      window.pfiVimeoSeek = function(s){return player.setCurrentTime(s).catch(function(){});};
      ['timeupdate','pause','seeked','ended'].forEach(function(event){
        player.on(event,function(data){send(event,data.seconds);});
      });
      window.pfiVimeoAttached = true;
      window.pfiVimeoAttaching = false;
      send('ready', await player.getCurrentTime());
    }).catch(function(){window.pfiVimeoAttaching = false;});
  }
  if (!window.Vimeo || !window.Vimeo.Player) {
    const script = document.createElement('script');
    script.src = 'https://player.vimeo.com/api/player.js';
    script.onerror = function(){window.pfiVimeoAttaching = false;};
    (document.head || document.documentElement).appendChild(script);
  }
  start(0);
})();
""";

  String _extractVideoId(String value) {
    final String trimmedValue = value.trim();

    // If API directly returns only Vimeo ID.
    if (RegExp(r'^\d+$').hasMatch(trimmedValue)) {
      return trimmedValue;
    }

    try {
      final Uri uri = Uri.parse(trimmedValue);

      for (final String segment in uri.pathSegments.reversed) {
        if (RegExp(r'^\d+$').hasMatch(segment)) {
          return segment;
        }
      }
    } catch (e) {
      debugPrint('VIMEO URL PARSE ERROR ======> $e');
    }

    return '';
  }

  // String? _extractPrivacyHash(String value) {
  //   final String trimmedValue = value.trim();

  //   try {
  //     final Uri uri = Uri.parse(trimmedValue);
  //     final List<String> segments = uri.pathSegments;

  //     // Example:
  //     // https://vimeo.com/1223571409/6ff7ce0cfc
  //     //
  //     // segments[0] = 1223571409
  //     // segments[1] = 6ff7ce0cfc

  //     if (segments.length >= 2 &&
  //         RegExp(r'^\d+$').hasMatch(segments[0]) &&
  //         segments[1].isNotEmpty) {
  //       return segments[1];
  //     }
  //   } catch (e) {
  //     debugPrint('VIMEO PRIVACY HASH PARSE ERROR ======> $e');
  //   }

  //   return null;
  // }

  String? _extractPrivacyHash(String value) {
    final String trimmedValue = value.trim();

    try {
      final Uri uri = Uri.parse(trimmedValue);

      // Case 1:
      // https://player.vimeo.com/video/123456789?h=abcdef1234
      // https://vimeo.com/123456789?h=abcdef1234
      final String? queryHash = uri.queryParameters['h'];

      if (queryHash != null && queryHash.trim().isNotEmpty) {
        return queryHash.trim();
      }

      // Case 2:
      // https://vimeo.com/123456789/abcdef1234
      final List<String> segments = uri.pathSegments
          .where((segment) => segment.trim().isNotEmpty)
          .toList();

      for (int i = 0; i < segments.length; i++) {
        if (RegExp(r'^\d+$').hasMatch(segments[i])) {
          if (i + 1 < segments.length) {
            final String possibleHash = segments[i + 1].trim();

            if (possibleHash.isNotEmpty &&
                !RegExp(r'^\d+$').hasMatch(possibleHash)) {
              return possibleHash;
            }
          }
        }
      }
    } catch (e) {
      debugPrint('VIMEO PRIVACY HASH PARSE ERROR ======> $e');
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final String videoId = _extractVideoId(widget.url);
    final String? privacyHash = _extractPrivacyHash(widget.url);


    if (videoId.isEmpty) {
      return const SizedBox(
        height: 200,
        child: Center(
          child: Text('Unable to load Vimeo video'),
        ),
      );
    }

    final player = VimeoVideoPlayer(
      videoId: videoId,
      privacyHash: privacyHash,
      // isAutoPlay: true
      isAutoPlay: defaultTargetPlatform != TargetPlatform.iOS,
      isLooping: false,
      isMuted: false,
      showTitle: false,
      showByline: false,
      showControls: widget.showControls,
      enableDNT: true,
      enableFullScreenOnPlay: false,
      backgroundColor: Colors.black,
      onReady: () {
        final controller = _controller;
        if (controller != null) unawaited(_attach(controller));
      },
      onInAppWebViewCreated: (controller) {
        if (_enabled) {
          _controller = controller;
          controller.addJavaScriptHandler(handlerName: 'pfiVimeoProgress', callback: (args) { _receive(args); return null; });
        }
      },
      onInAppWebViewLoadStart: (controller, uri) {
        debugPrint('VIMEO WEBVIEW LOAD START ======> $uri');
      },
      onInAppWebViewLoadStop: (controller, uri) {
        unawaited(_attach(controller));
      },
      onInAppWebViewReceivedError: (controller, request, error) {
        debugPrint(
          'VIMEO WEBVIEW ERROR ======> '
          'URL: ${request.url} | ERROR: ${error.description}',
        );
      },
      onPlay: () {
        debugPrint('VIMEO PLAYER PLAY ======> $videoId');
      },
      onPause: () {
        debugPrint('VIMEO PLAYER PAUSE ======> $videoId');
      },
      onFinish: () {
        debugPrint('VIMEO PLAYER FINISHED ======> $videoId');
      },
    );

    if (widget.fillParent) {
      return SizedBox.expand(child: player);
    }

    final video = Padding(
      padding: const EdgeInsets.only(top: 16),
      child: ClipRRect(
        borderRadius: borderRadius(),
        child: AspectRatio(
          aspectRatio: widget.aspectRatio,
          child: player,
        ),
      ),
    );
    if (!_enabled) return video;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        video,
        if (_ready && _duration > 0)
          Slider(
            value: (_drag ?? _position).clamp(0.0, _duration).toDouble(),
            max: _duration,
            label: Duration(seconds: (_drag ?? _position).round()).toString().split('.').first,
            onChanged: _seeking ? null : (value) => setState(() => _drag = value),
            onChangeEnd: _seeking ? null : _seek,
          ),
      ],
    );
  }
}
