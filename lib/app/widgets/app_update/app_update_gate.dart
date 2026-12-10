import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webinar/common/utils/constants.dart';
import 'package:webinar/config/colors.dart';

/// Runs outside the navigator so incoming routes cannot cover the update UI.
class AppUpdateGate extends StatefulWidget {
  const AppUpdateGate({super.key, required this.child});
  final Widget child;

  @override
  State<AppUpdateGate> createState() => _AppUpdateGateState();
}

class _AppUpdateGateState extends State<AppUpdateGate>
    with WidgetsBindingObserver {
  bool _initial = true;
  bool _checking = false;
  bool _opening = false;
  _RequiredUpdate? _required;
  String? _storeError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_check());
  }

  Future<void> _check() async {
    if (_checking) return;
    _checking = true;
    try {
      final platform = switch (defaultTargetPlatform) {
        TargetPlatform.android => 'android',
        TargetPlatform.iOS => 'ios',
        _ => null,
      };
      if (platform == null) return;
      final info = await PackageInfo.fromPlatform()
          .timeout(const Duration(seconds: 3));
      final installed = int.tryParse(info.buildNumber);
      if (installed == null) return;
      final uri = Uri.parse('${Constants.baseUrl}app-update').replace(
        queryParameters: {'platform': platform},
      );
      final response = await http.get(uri, headers: {
        'Accept': 'application/json',
        'x-api-key': Constants.apiKey,
        'Cache-Control': 'no-cache',
      }).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return;
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map || data['platform'] != platform) return;
      final enabled = data['force_update'];
      if (enabled != true && enabled != false && enabled != 0 && enabled != 1) return;
      final minimum = int.tryParse('${data['current_build_number']}');
      if (minimum == null || minimum < 0) return;
      if (enabled == false || enabled == 0 || installed >= minimum) {
        if (mounted) setState(() => _required = null);
        return;
      }
      final store = Uri.tryParse('${data['store_url'] ?? ''}');
      // Never lock users behind an invalid or unrelated store destination.
      if (store == null || store.scheme != 'https' ||
          (platform == 'android' && (store.host != 'play.google.com' ||
              store.path != '/store/apps/details' ||
              store.queryParameters['id'] != info.packageName)) ||
          (platform == 'ios' && (store.host != 'apps.apple.com' ||
              !RegExp(r'/id\d+/?$').hasMatch(store.path)))) {
        return;
      }
      String value(String key, String fallback) {
        final text = '${data[key] ?? ''}'.trim();
        return text.isEmpty ? fallback : text;
      }
      if (mounted) {
        setState(() {
        _required = _RequiredUpdate(
          installed: '${info.version} (${info.buildNumber})',
          latest: '${value('current_version', 'Latest')} ($minimum)',
          title: value('popup_title', 'A new update is available'),
          message: value('popup_message', 'Update Profit From It to continue.'),
          store: store,
          platform: platform,
        );
      });
      }
    } catch (_) {
      // Fail open on initial network failure. Retain an already confirmed lock.
    } finally {
      _checking = false;
      if (mounted) setState(() => _initial = false);
    }
  }

  Future<void> _openStore(_RequiredUpdate update) async {
    if (_opening) return;
    setState(() { _opening = true; _storeError = null; });
    try {
      if (!await launchUrl(update.store, mode: LaunchMode.externalApplication)) {
        throw StateError('Store unavailable');
      }
    } catch (_) {
      if (mounted) setState(() => _storeError = 'Could not open the store. Please try again.');
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_initial) {
      return Material(color: Colors.white, child: Center(
        child: CircularProgressIndicator(color: green77()),
      ));
    }
    final update = _required;
    if (update == null) return widget.child;
    return Material(
      color: const Color(0xff142344),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 300),
                builder: (context, opacity, child) => Opacity(opacity: opacity, child: child),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 32, offset: Offset(0, 12))]),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 76, height: 76,
                      decoration: BoxDecoration(color: green77().withValues(alpha: .09), shape: BoxShape.circle),
                      child: Icon(Icons.system_update_rounded, size: 40, color: green77())),
                    const SizedBox(height: 18),
                    Text('UPDATE REQUIRED', style: TextStyle(color: green77(), fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
                    const SizedBox(height: 12),
                    Text(update.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: Color(0xff142344))),
                    const SizedBox(height: 12),
                    Text(update.message, textAlign: TextAlign.center, style: TextStyle(color: grey5E, fontSize: 15, height: 1.5)),
                    const SizedBox(height: 24),
                    _version('INSTALLED VERSION', update.installed, false),
                    const SizedBox(height: 8),
                    _version('REQUIRED VERSION', update.latest, true),
                    const SizedBox(height: 24),
                    SizedBox(width: double.infinity, child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: green77(), foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 17), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      onPressed: _opening ? null : () => _openStore(update),
                      icon: Icon(update.platform == 'ios' ? Icons.apple : Icons.shop_rounded),
                      label: Text(_opening ? 'Opening store…' : 'Update Now', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    )),
                    if (_storeError != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_storeError!, textAlign: TextAlign.center, style: TextStyle(color: red49))),
                    const SizedBox(height: 14),
                    Text('An update is required to continue.', textAlign: TextAlign.center, style: TextStyle(color: grey5E, fontSize: 12)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _version(String label, String version, bool active) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: active ? green77().withValues(alpha: .07) : greyF8,
      borderRadius: BorderRadius.circular(12)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: active ? green77() : grey5E)),
      const SizedBox(height: 5),
      Text(version, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
    ]),
  );
}

class _RequiredUpdate {
  const _RequiredUpdate({required this.installed, required this.latest, required this.title,
    required this.message, required this.store, required this.platform});
  final String installed, latest, title, message, platform;
  final Uri store;
}
