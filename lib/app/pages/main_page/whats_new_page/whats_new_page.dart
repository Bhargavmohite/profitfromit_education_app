import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:webinar/app/models/whats_new_model.dart';
import 'package:webinar/app/services/guest_service/whats_new_service.dart';
import 'package:webinar/app/widgets/main_widget/home_widget/single_course_widget/vimeo_video_player_widget.dart';

/// Full-screen, vertical What's New story experience.
/// Swipe up/down to move between announcements; Know More opens the detail page.
class WhatsNewPage extends StatefulWidget {
  const WhatsNewPage(
      {super.key, this.release, this.isFirstOpen = false, this.onPresented});

  final WhatsNewRelease? release;
  final bool isFirstOpen;
  final Future<void> Function()? onPresented;

  @override
  State<WhatsNewPage> createState() => _WhatsNewPageState();
}

class _WhatsNewPageState extends State<WhatsNewPage> {
  static const Color _navy = Color(0xFF050B1B);
  static const Color _blue = Color(0xFF8CC8FF);
  static const Color _muted = Color(0xFFD1D8E8);

  WhatsNewRelease? _release;
  bool _loading = true;
  String? _error;
  int _activeIndex = 0;
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _release = widget.release;
    _loading = _release == null;
    if (_release == null) _loadRelease();
    if (widget.isFirstOpen && (_release?.reels.isNotEmpty ?? false)) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (mounted) {
          try {
            await widget.onPresented?.call();
          } catch (e) {
            debugPrint("Whats New acknowledgement failed: $e");
          }
        }
      });
    }
  }

  Future<void> _loadRelease() async {
    final result = await WhatsNewService.fetch();
    if (!mounted) return;
    setState(() {
      _release = result;
      _loading = false;
      _error = result == null ? WhatsNewService.lastError : null;
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _close([String action = '']) =>
      Navigator.of(context).pop<String>(action);

  void _openDetails(WhatsNewCard card) {
    setState(() => _showLibrary = true);
  }

  bool _showLibrary = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.isFirstOpen || _showLibrary) {
      return _FeatureLibrary(
          release: _release,
          loading: _loading,
          error: _error,
          retry: _loadRelease,
          close: _close);
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: _navy,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: PopScope(
        canPop: !widget.isFirstOpen,
        child: Scaffold(
          backgroundColor: _navy,
          body: _loading
              ? const Center(child: CircularProgressIndicator(color: _blue))
              : _buildStories(),
        ),
      ),
    );
  }

  Widget _buildStories() {
    final release = _release;
    if (release == null || !release.enabled || release.reels.isEmpty) {
      return _emptyState();
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _pageController,
          scrollDirection: Axis.vertical,
          itemCount: release.reels.length,
          onPageChanged: (index) => setState(() => _activeIndex = index),
          itemBuilder: (context, index) =>
              _story(release, release.reels[index], index),
        ),
        Positioned(
          left: 18,
          right: 18,
          top: MediaQuery.of(context).padding.top + 12,
          child: _topBar(release),
        ),
        if (release.reels.length > 1) Positioned(
          right: 18,
          bottom: MediaQuery.of(context).padding.bottom + 4,
          child: const Column(
            children: [
              Icon(Icons.swipe_up_rounded,
                  color: Colors.white70, size: 25),
              SizedBox(height: 4),
              Text('SWIPE',
                  style: TextStyle(
                      color: Colors.white70,
                      fontSize: 9,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _topBar(WhatsNewRelease release) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(release.reels.length, (index) {
            return Expanded(
              child: Container(
                height: 3,
                margin: EdgeInsets.only(
                    right: index == release.reels.length - 1 ? 0 : 5),
                decoration: BoxDecoration(
                  color: index <= _activeIndex
                      ? Colors.white
                      : Colors.white.withValues(alpha: .28),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .15),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.white24)),
              child: const Icon(Icons.auto_awesome_rounded,
                  color: Colors.white, size: 25),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("WHAT'S NEW",
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            letterSpacing: 2.1,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 3),
                    Text('Profit From It  •  ${release.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _muted, fontSize: 12)),
                  ]),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: _close,
              style: TextButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: .15),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 17, vertical: 12),
                  shape: const StadiumBorder(),
                  side: const BorderSide(color: Colors.white30)),
              child: const Text('Skip',
                  style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _story(WhatsNewRelease release, WhatsNewCard card, int index) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: _navy),
        if (card.hasVideo && index == _activeIndex)
          _AnnouncementVideo(
            card.videoUrl!,
            key: ValueKey('whats-new-reel-${card.id}-${card.videoUrl}'),
            fillParent: true,
            showControls: false,
          )
        else
          _videoPlaceholder(card),
        const IgnorePointer(
            child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, .15, .72, 1],
              colors: [
                Color(0xB8000615),
                Colors.transparent,
                Color(0x33000615),
                Color(0xF5000615)
              ],
            ),
          ),
        )),
        Positioned(
          left: 24,
          right: 24,
          bottom: MediaQuery.of(context).padding.bottom + 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                    color: const Color(0xFF244E83),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: _blue.withValues(alpha: .7))),
                child: Text(
                    card.tag.isEmpty ? 'LATEST UPDATE' : card.tag.toUpperCase(),
                    style: const TextStyle(
                        color: Color(0xFFD9EEFF),
                        fontSize: 10,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w900)),
              ),
              const SizedBox(height: 8),
              Text(card.title,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      height: 1.08,
                      letterSpacing: -.6,
                      fontWeight: FontWeight.w900),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              if (card.subtitle.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(card.subtitle,
                    style: const TextStyle(
                        color: Color(0xFFE0E5F0),
                        fontSize: 13,
                        height: 1.3,
                        fontWeight: FontWeight.w400),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: 170,
                height: 42,
                child: ElevatedButton.icon(
                  onPressed: () => _openDetails(card),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: const Text('Know More',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: _navy,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22))),
                ),
              ),
              const SizedBox(height: 10),
              Container(height: 1, color: Colors.white.withValues(alpha: .27)),
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.verified_outlined,
                    color: Color(0xFFD6E6FF), size: 19),
                const SizedBox(width: 10),
                const Expanded(
                    child: Text('An update from Profit From It',
                        style: TextStyle(
                            color: _muted,
                            fontSize: 11,
                            fontWeight: FontWeight.w500))),
                Text('${index + 1}/${release.reels.length}',
                    style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.w800)),
              ]),
            ],
          ),
        ),
      ],
    );
  }

  Widget _videoPlaceholder(WhatsNewCard card) {
    return Container(
      decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
            Color(0xFF122744),
            Color(0xFF050B1B),
            Color(0xFF101C35)
          ])),
      child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.play_circle_outline_rounded,
            color: Colors.white70, size: 76),
        const SizedBox(height: 12),
        Text(card.title,
            style: const TextStyle(
                color: Colors.white70, fontWeight: FontWeight.w700),
            textAlign: TextAlign.center),
      ])),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.auto_awesome_outlined, color: _blue, size: 58),
          const SizedBox(height: 18),
          const Text('Nothing new right now',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 9),
          Text(
              _error ??
                  'You are all caught up. Check back for new announcements.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, height: 1.5)),
          const SizedBox(height: 22),
          ElevatedButton(
              onPressed: _close,
              child: Text(widget.isFirstOpen ? 'Continue to Home' : 'Close')),
        ]),
      ),
    );
  }
}

class WhatsNewDetailsPage extends StatelessWidget {
  const WhatsNewDetailsPage({super.key, required this.card});
  final WhatsNewCard card;

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF071126);
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),
      appBar: AppBar(
          title: const Text("What's New",
              style: TextStyle(fontWeight: FontWeight.w900)),
          backgroundColor: Colors.white,
          foregroundColor: navy,
          elevation: 0),
      body: SafeArea(
        child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            children: [
              if (card.hasVideo) ...[
                Center(
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(maxWidth: 330, maxHeight: 590),
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: _AnnouncementVideo(card.videoUrl!,
                            aspectRatio: 9 / 16, showControls: true)),
                  ),
                ),
                const SizedBox(height: 22),
              ],
              if (card.tag.isNotEmpty)
                Text(card.tag.toUpperCase(),
                    style: const TextStyle(
                        color: Color(0xFF2865C7),
                        fontSize: 11,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w900)),
              const SizedBox(height: 9),
              Text(card.title,
                  style: const TextStyle(
                      color: navy,
                      fontSize: 27,
                      height: 1.15,
                      fontWeight: FontWeight.w900)),
              if (card.subtitle.trim().isNotEmpty) ...[
                const SizedBox(height: 13),
                Text(card.subtitle,
                    style: const TextStyle(
                        color: Color(0xFF58657A), fontSize: 15, height: 1.6)),
              ],
              if (card.hasAction) ...[
                const SizedBox(height: 24),
                SizedBox(
                    height: 54,
                    child: ElevatedButton.icon(
                      onPressed: () =>
                          Navigator.of(context).pop(card.ctaAction),
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: Text(card.ctaLabel,
                          style: const TextStyle(fontWeight: FontWeight.w900)),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: navy,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15))),
                    )),
              ],
            ]),
      ),
    );
  }
}

class _FeatureLibrary extends StatelessWidget {
  const _FeatureLibrary(
      {required this.release,
      required this.loading,
      required this.error,
      required this.retry,
      required this.close});
  final WhatsNewRelease? release;
  final bool loading;
  final String? error;
  final Future<void> Function() retry;
  final void Function([String]) close;
  @override
  Widget build(BuildContext context) {
    final data = release;
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),
      appBar: AppBar(
          title: const Text("What's New"),
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF071126)),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: retry,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          gradient: const LinearGradient(
                              colors: [Color(0xFF112A72), Color(0xFF0D3CCF)])),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('VERSION ${data?.version ?? ""}',
                                style: const TextStyle(
                                    color: Color(0xFFBBDFFF),
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 2)),
                            const SizedBox(height: 12),
                            Text(data?.title ?? 'Discover what’s new',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w900)),
                            const SizedBox(height: 8),
                            Text(data?.subtitle ?? '',
                                style: const TextStyle(
                                    color: Colors.white70, height: 1.5)),
                          ])),
                  const SizedBox(height: 24),
                  const Text('Explore the latest features',
                      style:
                          TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  if (data == null || !data.enabled || data.cards.isEmpty)
                    Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(error ?? 'You are all caught up.')),
                  if (data != null && data.enabled)
                    for (final card in data.cards)
                      Card(
                          margin: const EdgeInsets.only(bottom: 18),
                          elevation: 0,
                          color: Colors.white,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20)),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (card.imageUrl.isEmpty)
                                  const Padding(padding: EdgeInsets.fromLTRB(20, 18, 20, 0), child: Align(alignment: Alignment.centerLeft, child: Icon(Icons.auto_awesome_rounded, color: Color(0xFF0D3CCF), size: 28))),
                                if (card.imageUrl.isNotEmpty)
                                  Image.network(card.imageUrl,
                                      height: 170,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          const SizedBox(
                                              height: 80,
                                              child: Icon(Icons.auto_awesome))),
                                Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: const Color(0xFFEAF0FF), borderRadius: BorderRadius.circular(8)), child: Text(card.tag.isEmpty ? 'UPDATE' : card.tag.toUpperCase(),
                                              style: const TextStyle(
                                                  color: Color(0xFF2055A0),
                                                  fontWeight: FontWeight.bold,
                                                  letterSpacing: 1.2))),
                                          const SizedBox(height: 8),
                                          Text(card.title,
                                              style: const TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w800)),
                                          const SizedBox(height: 8),
                                          Text(card.subtitle,
                                              style: const TextStyle(
                                                  color: Color(0xFF58657A),
                                                  height: 1.5)),
                                          if (card.hasVideo)
                                            TextButton.icon(
                                                icon: const Icon(
                                                    Icons.play_circle_outline),
                                                label: const Text(
                                                    'Watch tutorial'),
                                                onPressed: () async {
                                                  final action = await Navigator
                                                          .of(context)
                                                      .push<String>(MaterialPageRoute(
                                                          builder: (_) =>
                                                              WhatsNewDetailsPage(
                                                                  card: card)));
                                                  if (action != null &&
                                                      action.isNotEmpty &&
                                                      context.mounted) {
                                                    close(action);
                                                  }
                                                }),
                                          if (card.hasAction)
                                            SizedBox(
                                                width: double.infinity,
                                                child: ElevatedButton.icon(
                                                    style: ElevatedButton
                                                        .styleFrom(
                                                            backgroundColor:
                                                                const Color(
                                                                    0xFF071126),
                                                            foregroundColor:
                                                                Colors.white),
                                                    onPressed: () =>
                                                        close(card.ctaAction),
                                                    icon: const Icon(
                                                        Icons.arrow_forward),
                                                    label:
                                                        Text(card.ctaLabel))),
                                        ])),
                              ])),
                ],
              )),
    );
  }
}

class _AnnouncementVideo extends StatefulWidget {
  const _AnnouncementVideo(this.url,
      {super.key,
      this.fillParent = false,
      this.aspectRatio = 16 / 9,
      this.showControls = true});
  final String url;
  final bool fillParent, showControls;
  final double aspectRatio;
  @override
  State<_AnnouncementVideo> createState() => _AnnouncementVideoState();
}

class _AnnouncementVideoState extends State<_AnnouncementVideo>
    with WidgetsBindingObserver {
  VideoPlayerController? player;
  bool failed = false;
  bool get isVimeo =>
      RegExp(r'^\d+$').hasMatch(widget.url) ||
      ['vimeo.com', 'www.vimeo.com', 'player.vimeo.com']
          .contains(Uri.tryParse(widget.url)?.host);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!isVimeo) {
      final p = VideoPlayerController.networkUrl(Uri.parse(widget.url));
      player = p;
      p.initialize().then((_) async {
        if (!mounted) return;
        await p.setLooping(widget.fillParent);
        if (!mounted) return;
        if (widget.fillParent) await p.play();
        if (mounted) setState(() {});
      }).catchError((Object e) {
        if (mounted) setState(() => failed = true);
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) player?.pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (isVimeo) {
      return VimeoVideoPlayerWidget(widget.url,
          fillParent: widget.fillParent,
          aspectRatio: widget.aspectRatio,
          showControls: widget.showControls);
    }
    final p = player;
    if (failed) {
      return const Center(
          child:
              Text('Video unavailable', style: TextStyle(color: Colors.white)));
    }
    if (p == null || !p.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return GestureDetector(
        onTap: () {
          setState(() {
            if (p.value.isPlaying) {
              p.pause();
            } else {
              p.play();
            }
          });
        },
        child: widget.fillParent
            ? ClipRect(
                child: SizedBox.expand(
                    child: FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                            width: p.value.size.width,
                            height: p.value.size.height,
                            child: VideoPlayer(p)))))
            : AspectRatio(
                aspectRatio: p.value.aspectRatio,
                child: Stack(alignment: Alignment.center, children: [
                  VideoPlayer(p),
                  if (!p.value.isPlaying)
                    const Icon(Icons.play_circle_fill,
                        color: Colors.white, size: 48)
                ])));
  }
}
