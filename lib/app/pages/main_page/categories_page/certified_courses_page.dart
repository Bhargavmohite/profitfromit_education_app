import 'package:webinar/config/assets.dart';
import 'package:webinar/common/utils/video_duration.dart';
import 'package:webinar/app/widgets/main_widget/home_widget/home_widget.dart';
import 'package:easebuzz_flutter/easebuzz_flutter.dart';
import 'dart:convert';
import 'package:webinar/common/common.dart';
import 'package:webinar/common/components.dart';
import 'package:webinar/config/styles.dart';
import 'package:webinar/config/colors.dart';
import 'package:webinar/app/pages/main_page/home_page/single_course_page/single_course_page.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import 'package:webinar/common/data/app_data.dart';
import 'package:webinar/common/utils/constants.dart';
import 'package:webinar/app/widgets/main_widget/home_widget/single_course_widget/vimeo_video_player_widget.dart';

const _blue = Color(0xFF0D3CCF);
const _navy = Color(0xFF101C35);
const _bg = Color(0xFFF4F6FA);
String _text(dynamic v) => v?.toString() ?? '';
List _list(dynamic v) => v is List ? v : [];

String? _certifiedDurationKey(dynamic lesson) =>
    VideoDuration.certifiedKey(lesson['id'], lesson['video']);

int? _certifiedSeconds(dynamic lesson) => VideoDuration.resolve(
    _certifiedDurationKey(lesson), lesson['video_duration_seconds']);

String? _certifiedVideoSummary(Iterable lessons) => VideoDuration.summary(
    lessons.where((l) => _text(l['video']).trim().isNotEmpty)
        .map<int?>(_certifiedSeconds));

String? _certifiedVideoLabel(dynamic lesson) {
  if (_text(lesson['video']).trim().isEmpty) return null;
  final seconds = _certifiedSeconds(lesson);
  return seconds == null ? 'Video lesson'
      : 'Video lesson · ${VideoDuration.format(seconds)}';
}

String _examStatus(dynamic result, String fallback) {
  if (result is! Map) return fallback;
  return '${result['is_passed'] == true ? 'Passed' : 'Not passed'} • Score ${result['score']} / ${result['total_marks']}';
}

class _Api {
  static String url(String path) =>
      '${Constants.baseUrl}certified-learning/$path';
  static Future<Map<String, String>> headers() async => {
        'Authorization': 'Bearer ${await AppData.getAccessToken()}',
        'x-api-key': Constants.apiKey,
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      };
  static Future<Map<String, dynamic>> request(String path,
      [Map<String, dynamic>? body]) async {
    final h = await headers();
    final uri = Uri.parse(url(path));
    final r = await (body == null
            ? http.get(uri, headers: h)
            : http.post(uri, headers: h, body: jsonEncode(body)))
        .timeout(const Duration(seconds: 25));
    final dynamic data = jsonDecode(utf8.decode(r.bodyBytes));
    if (r.statusCode != 200 || data is! Map || data['success'] == false) {
      throw Exception(data is Map
          ? data['message'] ?? 'Unable to load content (${r.statusCode}).'
          : 'Unable to load content.');
    }
    return Map<String, dynamic>.from(data);
  }
}

void _message(BuildContext c, Object e) => ScaffoldMessenger.of(c).showSnackBar(
    SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
Future<void> _open(BuildContext c, Widget page) async {
  // Use the same static route names as regular courses for activity tracking.
  final String? name = page is _CertifiedLearningPage ? '/learning-page'
      : page is _PdfPage && page.authenticated ? '/certificates-details'
      : page is _LessonPage || page is _PdfPage ? '/single-content'
      : page is _ExamPage ? '/quiz' : null;
  await Navigator.of(c).push(MaterialPageRoute(
      settings: RouteSettings(name: name), builder: (_) => page));
}

Widget _panel(Widget child) => Card(
    elevation: 0,
    color: Colors.white,
    margin: const EdgeInsets.only(bottom: 14),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    clipBehavior: Clip.antiAlias,
    child: child);
Widget _heading(String title, String subtitle) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(colors: [_navy, _blue])),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.workspace_premium_outlined,
          color: Colors.white, size: 34),
      const SizedBox(height: 14),
      Text(title,
          style: const TextStyle(
              color: Colors.white, fontSize: 25, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      Text(subtitle, style: const TextStyle(color: Colors.white70, height: 1.5))
    ]));
Widget _image(dynamic url) => _text(url).isEmpty
    ? const SizedBox.shrink()
    : Image.network(_text(url),
        height: 165,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const SizedBox(
            height: 80, child: Icon(Icons.school_outlined, color: _blue)));

/// Home carousel uses the same card dimensions and surface as regular courses.
class CertifiedCoursesHomeSection extends StatefulWidget {
  const CertifiedCoursesHomeSection({super.key});
  @override
  State<CertifiedCoursesHomeSection> createState() =>
      _CertifiedCoursesHomeSectionState();
}

class _CertifiedCoursesHomeSectionState
    extends State<CertifiedCoursesHomeSection> {
  late Future<Map<String, dynamic>> _courses;
  @override
  void initState() {
    super.initState();
    _courses = _Api.request('courses');
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
      future: _courses,
      builder: (context, snapshot) {
        final courses = _list(snapshot.data?['courses']);
        if (snapshot.connectionState == ConnectionState.done &&
            !snapshot.hasError &&
            courses.isEmpty) {
          return const SizedBox.shrink();
        }
        return Padding(
            padding: const EdgeInsets.only(bottom: 15),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              HomeWidget.titleAndMore('Certified Courses',
                  subtitle: 'Learn, practice and earn your course certificate',
                  onTapViewAll: () =>
                      _open(context, const CertifiedCoursesPage())),
              if (snapshot.hasError)
                TextButton.icon(
                    onPressed: () =>
                        setState(() => _courses = _Api.request('courses')),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry certified courses'))
              else if (snapshot.connectionState != ConnectionState.done)
                const SizedBox(
                    height: 100,
                    child: Center(child: CircularProgressIndicator()))
              else
                SizedBox(
                    height: 232,
                    child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 4),
                        itemCount: courses.length,
                        itemBuilder: (context, index) {
                          final course = courses[index];
                          return Padding(
                              padding:
                                  const EdgeInsetsDirectional.only(end: 12),
                              child: Material(
                                  color: Colors.white,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                      side: const BorderSide(
                                          color: Color(0xFFE7EBF4))),
                                  child: InkWell(
                                      borderRadius: BorderRadius.circular(18),
                                      onTap: () => Navigator.of(context)
                                          .pushNamed(SingleCoursePage.pageName,
                                              arguments:
                                                  CertifiedCourseArguments(
                                                      _text(course['id']))),
                                      child: SizedBox(
                                          width: 178,
                                          child: Padding(
                                              padding: const EdgeInsets.all(10),
                                              child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    ClipRRect(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(15),
                                                        child: SizedBox(
                                                            height: 100,
                                                            width: 158,
                                                            child: _text(course[
                                                                        'thumbnail'])
                                                                    .isEmpty
                                                                ? const Icon(Icons
                                                                    .school_outlined)
                                                                : fadeInImage(
                                                                    _text(course[
                                                                        'thumbnail']),
                                                                    158,
                                                                    100))),
                                                    const SizedBox(height: 8),
                                                    Text(_text(course['title']),
                                                        style: style14Regular()
                                                            .copyWith(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700),
                                                        maxLines: 3,
                                                        overflow: TextOverflow
                                                            .ellipsis),
                                                    const Spacer(),
                                                    Text(
                                                        course['enrolled'] ==
                                                                true
                                                            ? 'Enrolled'
                                                            : '₹${course['price']}',
                                                        style: style14Regular()
                                                            .copyWith(
                                                                color:
                                                                    green77())),
                                                  ]))))));
                        }))
            ]));
      });
}

class CertifiedCoursesPage extends StatelessWidget {
  const CertifiedCoursesPage({super.key});
  @override
  Widget build(BuildContext context) => _DataPage(
      title: 'Certified Courses',
      path: 'courses',
      builder: (c, data) => [
            if (_list(data['courses']).isEmpty)
              const Text('No certified courses published yet.'),
            for (final course in _list(data['courses']))
              _panel(InkWell(
                  onTap: () => Navigator.of(c).pushNamed(
                      SingleCoursePage.pageName,
                      arguments:
                          CertifiedCourseArguments(course['id'].toString())),
                  child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(children: [
                        ClipRRect(
                            borderRadius: borderRadius(radius: 15),
                            child: SizedBox(
                                width: 135,
                                height: 85,
                                child: _text(course['thumbnail']).isEmpty
                                    ? const Icon(Icons.school_outlined)
                                    : fadeInImage(
                                        _text(course['thumbnail']), 135, 85))),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(_text(course['title']),
                                  style: style16Bold(),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 8),
                              Text(
                                  course['enrolled'] == true
                                      ? 'Enrolled'
                                      : '₹${course['price']}',
                                  style: style14Regular()
                                      .copyWith(color: green77()))
                            ])),
                        const Icon(Icons.chevron_right, color: Colors.grey)
                      ]))))
          ]);
}

class _DataPage extends StatefulWidget {
  const _DataPage(
      {required this.title, required this.path, required this.builder});
  final String title, path;
  final List<Widget> Function(BuildContext, Map<String, dynamic>) builder;
  @override
  State<_DataPage> createState() => _DataPageState();
}

class _DataPageState extends State<_DataPage> {
  late Future<Map<String, dynamic>> future;
  @override
  void initState() {
    super.initState();
    future = _Api.request(widget.path);
  }

  Future<void> refresh() async {
    setState(() => future = _Api.request(widget.path));
    try {
      await future;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: appbar(title: widget.title),
      body: FutureBuilder<Map<String, dynamic>>(
          future: future,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (s.hasError) {
              return Center(
                  child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(s.error.toString(), textAlign: TextAlign.center),
                        TextButton(
                            onPressed: refresh, child: const Text('Retry'))
                      ])));
            }
            return RefreshIndicator(
                onRefresh: refresh,
                child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: widget.builder(c, s.data!)));
          }));
}

class CertifiedCourseArguments {
  const CertifiedCourseArguments(this.id, {this.lessonId});
  final String id;
  final String? lessonId;
}

class CertifiedCourseDetails extends StatefulWidget {
  const CertifiedCourseDetails({super.key, required this.id, this.lessonId});
  final String id;
  final String? lessonId;
  @override
  State<CertifiedCourseDetails> createState() => _CertifiedCourseDetailsState();
}

class _CertifiedCourseDetailsState extends State<CertifiedCourseDetails>
    with SingleTickerProviderStateMixin {
  bool paying = false;
  String? pendingOrder;
  Future<void> checkout(dynamic amount) async {
    if (paying) return;
    setState(() => paying = true);
    try {
      final session = await _Api.request(
          'courses/${widget.id}/checkout', {'amount': amount});
      if (!mounted) return;
      if (session['paid'] == true) {
        await refresh();
        return;
      }
      pendingOrder = _text(session['order_id']);
      try {
        await EasebuzzFlutter().payWithEasebuzz(
            _text(session['access_key']), _text(session['mode']));
      } catch (_) {}
      if (mounted) await verifyPayment();
    } catch (e) {
      if (mounted) _message(context, e);
    } finally {
      if (mounted) setState(() => paying = false);
    }
  }

  Future<void> verifyPayment() async {
    final order = pendingOrder;
    if (order == null) return;
    final result =
        await _Api.request('courses/${widget.id}/payment/$order', {});
    if (!mounted) return;
    if (result['paid'] == true) {
      pendingOrder = null;
      await refresh();
    } else {
      _message(
          context, 'Payment not confirmed. Check status before paying again.');
    }
  }

  Future<void> checkPending() async {
    if (paying) return;
    setState(() => paying = true);
    try {
      await verifyPayment();
    } catch (e) {
      if (mounted) _message(context, e);
    } finally {
      if (mounted) setState(() => paying = false);
    }
  }

  late final TabController tabs;
  late Future<Map<String, dynamic>> future;
  bool _searchLessonHandled = false;
  @override
  void initState() {
    super.initState();
    tabs = TabController(
        length: 4, vsync: this, initialIndex: widget.lessonId == null ? 0 : 1);
    future = _Api.request('courses/${widget.id}');
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    setState(() => future = _Api.request('courses/${widget.id}'));
    try {
      await future;
    } catch (_) {}
  }

  Future<void> visit(Widget page) async {
    await _open(context, page);
    if (mounted) await refresh();
  }

  @override
  Widget build(BuildContext context) => directionality(
      child: Scaffold(
          appBar: appbar(title: 'Course Overview'),
          body: FutureBuilder<Map<String, dynamic>>(
              future: future,
              builder: (c, s) {
                if (s.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (s.hasError) {
                  return Center(
                      child: TextButton(
                          onPressed: refresh,
                          child: const Text('Unable to load course. Retry')));
                }
                final d = s.data!;
                final enrolled = d['enrolled'] == true;
                final modules = _list(d['modules']);
                final id = widget.id;
                final lessons =
                    modules.expand((m) => _list(m['lessons'])).toList();
                if (widget.lessonId != null && !_searchLessonHandled) {
                  _searchLessonHandled = true;
                  final matches =
                      lessons.where((l) => _text(l['id']) == widget.lessonId);
                  final selected = matches.isEmpty ? null : matches.first;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
                      return;
                    }
                    if (selected != null &&
                        enrolled &&
                        _text(selected['video']).isNotEmpty) {
                      visit(_CertifiedLearningPage(id: id,
                          lessonId: _text(selected['id'])));
                    } else {
                      _message(
                          context,
                          !enrolled
                              ? 'Enroll in this course to unlock this video.'
                              : 'This video is no longer available.');
                    }
                  });
                }
                final done =
                    lessons.where((l) => l['completed'] == true).length;
                final content = <Widget>[
                  if (enrolled && _text(d['book']).isNotEmpty)
                    _panel(ListTile(
                        leading: const Icon(Icons.picture_as_pdf, color: _blue),
                        title: const Text('Study book'),
                        onTap: () => visit(_CertifiedLearningPage(id: id)))),
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text('Course curriculum',
                          style: TextStyle(
                              fontSize: 21, fontWeight: FontWeight.bold))),
                  for (final m in modules)
                    _panel(ExpansionTile(
                        initiallyExpanded: widget.lessonId != null &&
                            _list(m['lessons'])
                                .any((l) => _text(l['id']) == widget.lessonId),
                        title: Text(_text(m['title']),
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                            '${_list(m['lessons']).length} lessons${m['passed'] == true ? ' • Quiz passed' : ''}'),
                        children: [
                          for (final l in _list(m['lessons']))
                            ListTile(
                                leading: Icon(
                                    !enrolled
                                        ? Icons.lock_outline
                                        : l['completed'] == true
                                            ? Icons.check_circle
                                            : Icons.play_circle_outline,
                                    color: _blue),
                                title: Text(_text(l['title'])),
                                onTap: enrolled
                                    ? () => visit(_CertifiedLearningPage(id: id,
                                        moduleId: _text(m['id'])))
                                    : null),
                          if (enrolled && _text(m['pdf']).isNotEmpty)
                            ListTile(
                                leading: const Icon(Icons.picture_as_pdf),
                                title: const Text('Module study material'),
                                onTap: () =>
                                    visit(_CertifiedLearningPage(id: id, moduleId: _text(m['id'])))),
                          ListTile(
                              leading: const Icon(Icons.quiz_outlined),
                              title: const Text('Module quiz'),
                              subtitle: Text(_examStatus(
                                  m['quiz_result'],
                                  m['quiz_ready'] == true
                                      ? '10 questions'
                                      : 'Complete lessons to unlock')),
                              onTap: enrolled && m['quiz_ready'] == true
                                  ? () => visit(_CertifiedLearningPage(id: id, initialTab: 1))
                                  : null)
                        ])),
                  _panel(ListTile(
                      leading:
                          const Icon(Icons.assignment_outlined, color: _blue),
                      title: const Text('Mock test'),
                      subtitle: Text(_examStatus(
                          d['mock_result'],
                          d['mock_ready'] == true
                              ? '100 questions'
                              : 'Pass all module quizzes to unlock')),
                      onTap: d['mock_ready'] == true
                          ? () => visit(_CertifiedLearningPage(id: id, initialTab: 1))
                          : null)),
                  _panel(ListTile(
                      leading:
                          const Icon(Icons.workspace_premium, color: _blue),
                      title: const Text('Certificate'),
                      subtitle: Text(d['certificate'] == true
                          ? 'View your certificate'
                          : 'Pass the mock test to unlock'),
                      onTap: d['certificate'] == true
                          ? () => visit(_CertifiedLearningPage(id: id, initialTab: 2))
                          : null))
                ];
                return Column(children: [
                  Expanded(
                      child: NestedScrollView(
                          headerSliverBuilder: (_, __) => [
                                SliverToBoxAdapter(
                                    child: Padding(
                                        padding: padding(),
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              space(14),
                                              Text(_text(d['title']),
                                                  style: style16Bold()),
                                              space(8),
                                              Text('Certified Courses',
                                                  style: style14Regular()
                                                      .copyWith(
                                                          color: green77())),
                                              space(18),
                                              if (_text(d['thumbnail'])
                                                  .isNotEmpty)
                                                ClipRRect(
                                                    borderRadius:
                                                        borderRadius(),
                                                    child: fadeInImage(
                                                        _text(d['thumbnail']),
                                                        getSize().width,
                                                        210)),
                                              space(24),
                                            ]))),
                                SliverAppBar(
                                    pinned: true,
                                    automaticallyImplyLeading: false,
                                    backgroundColor: Theme.of(context)
                                        .scaffoldBackgroundColor,
                                    titleSpacing: 0,
                                    title: tabBar((_) {}, tabs, const [
                                      Tab(text: 'Information', height: 32),
                                      Tab(text: 'Content', height: 32),
                                      Tab(text: 'Reviews', height: 32),
                                      Tab(text: 'Comments', height: 32)
                                    ])),
                              ],
                          body: TabBarView(controller: tabs, children: [
                            ListView(padding: padding(vertical: 12), children: [
                              if (enrolled) ...[
                                Text(
                                    '$done of ${lessons.length} lessons completed',
                                    style: style14Regular()),
                                space(8),
                                LinearProgressIndicator(
                                    value: lessons.isEmpty
                                        ? 0
                                        : done / lessons.length),
                                space(20)
                              ],
                              Text(_text(d['description']),
                                  style: style14Regular()),
                              space(20),
                            ]),
                            ListView(
                                padding: padding(vertical: 12),
                                children: content),
                            const Center(
                                child: Text(
                                    'Reviews are not available for this course.')),
                            const Center(
                                child: Text(
                                    'Comments are not available for this course.')),
                          ]))),
                  SafeArea(
                      top: false,
                      child: Container(
                          width: double.infinity,
                          padding: padding(vertical: 16),
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(28)),
                              boxShadow: [boxShadow(Colors.black12)]),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            if (!enrolled) ...[
                              Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Price',
                                        style: style14Regular()
                                            .copyWith(color: greyA5)),
                                    Text('₹${d['price']}',
                                        style: style16Bold()
                                            .copyWith(color: green77()))
                                  ]),
                              space(16)
                            ],
                            if (enrolled)
                              button(
                                  onTap: () =>
                                      visit(_CertifiedLearningPage(id: id)),
                                  width: double.infinity,
                                  height: 52,
                                  text: 'Continue Learning',
                                  bgColor: green77(),
                                  textColor: Colors.white)
                            else ...[
                              button(
                                  onTap: () => checkout(d['price']),
                                  width: double.infinity,
                                  height: 52,
                                  text: paying
                                      ? 'Please wait…'
                                      : 'Enroll on Course',
                                  bgColor: green77(),
                                  textColor: Colors.white),
                              if (pendingOrder != null)
                                TextButton(
                                    onPressed: paying ? null : checkPending,
                                    child: const Text('Check payment status'))
                            ],
                          ]))),
                ]);
              })));
}

class _PdfPage extends StatelessWidget {
  const _PdfPage({required this.url, this.authenticated = false});
  final String url;
  final bool authenticated;
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(authenticated ? 'Certificate' : 'Course Details')),
      body: authenticated
          ? FutureBuilder<Map<String, String>>(
              future: _Api.headers(),
              builder: (c, s) => s.hasData
                  ? SfPdfViewer.network(url, headers: s.data!)
                  : s.hasError
                      ? const Center(child: Text('Unable to open document'))
                      : const Center(child: CircularProgressIndicator()))
          : SfPdfViewer.network(url));
}

class _CertifiedLearningPage extends StatefulWidget {
  const _CertifiedLearningPage({required this.id, this.moduleId,
    this.lessonId, this.initialTab = 0});
  final String id;
  final String? moduleId;
  final String? lessonId;
  final int initialTab;
  @override
  State<_CertifiedLearningPage> createState() => _CertifiedLearningPageState();
}

class _CertifiedLearningPageState extends State<_CertifiedLearningPage>
    with SingleTickerProviderStateMixin {
  late final TabController tabs;
  late Future<Map<String, dynamic>> future;
  final Set<String> expanded = {};
  bool _incomingLessonHandled = false;
  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 3, vsync: this, initialIndex: widget.initialTab);
    if (widget.moduleId != null) expanded.add(widget.moduleId!);
    future = _loadCourse();
  }

  Future<Map<String, dynamic>> _loadCourse() async {
    await VideoDuration.load();
    return _Api.request('courses/${widget.id}');
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    if (!mounted) return;
    setState(() => future = _loadCourse());
    try {
      await future;
    } catch (_) {}
  }

  Future<void> visit(Widget page) async {
    await _open(context, page);
    if (mounted) await refresh();
  }

  Future<void> openLesson(
      Map<String, dynamic> lesson, List<Map<String, dynamic>> sequence) async {
    Map<String, dynamic> current = lesson;
    while (mounted) {
      final result = await Navigator.of(context).push<Object>(MaterialPageRoute(
          settings: const RouteSettings(name: '/single-content'),
          builder: (_) => _LessonPage(lesson: current, sequence: sequence)));
      if (!mounted) return;
      await refresh();
      if (!mounted) return;
      Map<String, dynamic> data;
      try {
        data = await future;
      } catch (_) {
        return;
      }
      if (!mounted) return;
      final all =
          _list(data['modules']).expand((m) => _list(m['lessons'])).toList();
      if (all.isNotEmpty && all.every((l) => l['completed'] == true)) {
        tabs.animateTo(data['certificate'] == true ? 2 : 1);
        return;
      }
      if (result is! Map<String, dynamic>) return;
      current = Map<String, dynamic>.from(all.firstWhere(
          (l) => _text(l['id']) == _text(result['id']),
          orElse: () => result));
    }
  }

  Future<void> openExam(String kind, String id) async {
    await _open(context, _ExamPage(kind: kind, id: id));
    if (!mounted) return;
    await refresh();
    if (!mounted) return;
    try {
      final data = await future;
      if (mounted && data['certificate'] == true) tabs.animateTo(2);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => directionality(
      child: Scaffold(
          appBar: appbar(title: 'Course Learning'),
          body: FutureBuilder<Map<String, dynamic>>(
              future: future,
              builder: (c, s) {
                if (s.connectionState != ConnectionState.done) {
                  return Center(child: loading());
                }
                if (s.hasError) {
                  return Center(
                      child: TextButton(
                          onPressed: refresh,
                          child: const Text('Unable to load content. Retry')));
                }
                final d = s.data!;
                if (d['enrolled'] != true) {
                  return const Center(child: Text('Enrollment required.'));
                }
                final modules = _list(d['modules']);
                final lessons = modules
                    .expand((m) => _list(m['lessons']))
                    .map((l) => Map<String, dynamic>.from(l))
                    .toList();
                final courseVideoSummary = _certifiedVideoSummary(lessons);
                if (widget.lessonId != null && !_incomingLessonHandled) {
                  _incomingLessonHandled = true;
                  final matches = lessons.where((l) => _text(l['id']) == widget.lessonId);
                  final selected = matches.isEmpty ? null : matches.first;
                  if (selected != null) {
                    for (final m in modules) {
                      if (_list(m['lessons']).any((l) => _text(l['id']) == widget.lessonId)) {
                        expanded.add(_text(m['id']));
                      }
                    }
                  }
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
                    if (selected != null && _text(selected['video']).isNotEmpty) {
                      openLesson(selected, lessons);
                    } else {
                      _message(context, 'This video is no longer available.');
                    }
                  });
                }
                return Column(children: [
                  tabBar((_) {}, tabs, const [
                    Tab(text: 'Content', height: 32),
                    Tab(text: 'Quizzes', height: 32),
                    Tab(text: 'Certificate', height: 32)
                  ]),
                  space(8),
                  Expanded(
                      child: TabBarView(controller: tabs, children: [
                    ListView(padding: padding(), children: [
                      if (courseVideoSummary != null)
                        _panel(ListTile(leading: const Icon(Icons.schedule_outlined),
                            title: Text(courseVideoSummary, style: style14Regular()))),
                      if (_text(d['book']).isNotEmpty)
                        _panel(ListTile(
                            title: const Text('Study book'),
                            leading: const Icon(Icons.picture_as_pdf),
                            onTap: () =>
                                visit(_PdfPage(url: _text(d['book']))))),
                      for (final m in modules)
                        Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: borderRadius(radius: 15)),
                            child: Column(children: [
                              Row(children: [
                                Expanded(
                                    child: horizontalChapterItem(
                                        green77(),
                                        AppAssets.categorySvg,
                                        _text(m['title']),
                                        '${_list(m['lessons']).length} Lessons',
                                        () {
                                  setState(() {
                                    final key = _text(m['id']);
                                    if (!expanded.add(key)) {
                                      expanded.remove(key);
                                    }
                                  });
                                },
                                        transparentColor: true,
                                        isFixWidth: true,
                                        iconColor: Colors.white)),
                                Icon(
                                    expanded.contains(_text(m['id']))
                                        ? Icons.keyboard_arrow_up
                                        : Icons.keyboard_arrow_down,
                                    color: greyA5),
                                space(0, width: 12)
                              ]),
                              if (_certifiedVideoSummary(_list(m['lessons'])) != null)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                                  child: Align(alignment: Alignment.centerLeft,
                                    child: Text(_certifiedVideoSummary(_list(m['lessons']))!,
                                        style: style12Regular())),
                                ),
                              if (expanded.contains(_text(m['id']))) ...[
                                for (final l in _list(m['lessons']))
                                  ListTile(
                                      leading: Icon(
                                          l['completed'] == true
                                              ? Icons.check_circle
                                              : Icons.play_circle_outline,
                                          color: green77()),
                                      title: Text(_text(l['title']),
                                          style: style14Regular()),
                                      subtitle: _certifiedVideoLabel(l) == null ? null
                                          : Text(_certifiedVideoLabel(l)!),
                                      onTap: () => openLesson(
                                          Map<String, dynamic>.from(l),
                                          lessons)),
                                if (_text(m['pdf']).isNotEmpty)
                                  ListTile(
                                      leading: const Icon(Icons.picture_as_pdf),
                                      title:
                                          const Text('Module study material'),
                                      onTap: () => visit(
                                          _PdfPage(url: _text(m['pdf'])))),
                              ]
                            ])),
                    ]),
                    ListView(padding: padding(), children: [
                      for (final m in modules)
                        _panel(ListTile(
                            leading:
                                Icon(Icons.quiz_outlined, color: green77()),
                            title: Text(_text(m['title'])),
                            subtitle: Text(_examStatus(
                                m['quiz_result'],
                                m['quiz_ready'] == true
                                    ? '10 questions'
                                    : 'Complete lessons to unlock')),
                            onTap: () {
                              if (m['quiz_ready'] == true) {
                                openExam('quiz', _text(m['id']));
                              } else {
                                _message(context,
                                    'Complete all lessons in this module to unlock the quiz.');
                              }
                            })),
                      _panel(ListTile(
                          title: const Text('Mock test'),
                          subtitle: Text(_examStatus(
                              d['mock_result'],
                              d['mock_ready'] == true
                                  ? '100 questions'
                                  : 'Pass all module quizzes to unlock')),
                          onTap: () {
                            if (d['mock_ready'] == true) {
                              openExam('mock', widget.id);
                            } else {
                              _message(context,
                                  'Pass all module quizzes to unlock the mock test.');
                            }
                          }))
                    ]),
                    ListView(padding: padding(), children: [
                      _panel(ListTile(
                          leading:
                              Icon(Icons.workspace_premium, color: green77()),
                          title: const Text('Certificate'),
                          subtitle: Text(d['certificate'] == true
                              ? 'View your certificate'
                              : 'Pass the mock test to unlock'),
                          onTap: d['certificate'] == true
                              ? () => visit(_PdfPage(
                                  url: _Api.url('certificate/${widget.id}'),
                                  authenticated: true))
                              : null))
                    ]),
                  ]))
                ]);
              })));
}

class _LessonPage extends StatefulWidget {
  const _LessonPage({required this.lesson, this.sequence = const []});
  final Map<String, dynamic> lesson;
  final List<Map<String, dynamic>> sequence;
  @override
  State<_LessonPage> createState() => _LessonPageState();
}

class _LessonPageState extends State<_LessonPage> {
  YoutubePlayerController? yt;
  bool busy = false;
  late bool completed;
  bool get vimeo => RegExp(r'(^\d+$|vimeo\.com)', caseSensitive: false)
      .hasMatch(_text(widget.lesson['video']));
  @override
  void initState() {
    super.initState();
    completed = widget.lesson['completed'] == true;
    if (!vimeo) {
      final id = YoutubePlayer.convertUrlToId(_text(widget.lesson['video']));
      if (id != null) {
        yt = YoutubePlayerController(
            initialVideoId: id,
            flags: YoutubePlayerFlags(
                autoPlay: false,
                startAt: int.tryParse(_text(widget.lesson['position'])) ?? 0));
        final controller = yt!;
        final key = _certifiedDurationKey(widget.lesson);
        controller.addListener(() {
          if (!mounted || yt != controller) return;
          final seconds = controller.metadata.duration.inSeconds;
          if (seconds > 0) VideoDuration.remember(key, seconds);
        });
      }
    }
  }

  @override
  void dispose() {
    yt?.dispose();
    super.dispose();
  }

  Future<void> save(bool value, {bool next = false}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await _Api.request('lessons/${widget.lesson['id']}/progress', {
        'completed': value,
        if (yt != null) 'position': yt!.value.position.inSeconds
      });
      if (!mounted) return;
      setState(() => completed = completed || value);
      if (next) {
        final index = widget.sequence
            .indexWhere((l) => _text(l['id']) == _text(widget.lesson['id']));
        if (index >= 0 && index + 1 < widget.sequence.length) {
          yt?.pause();
          Navigator.pop(context, widget.sequence[index + 1]);
        } else {
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      if (mounted) _message(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => directionality(
      child: Scaffold(
          appBar: appbar(title: 'Course Details'),
          body: ListView(padding: padding(), children: [
            space(16),
            Text(_text(widget.lesson['title']), style: style16Bold()),
            space(8),
            vimeo
                ? VimeoVideoPlayerWidget(_text(widget.lesson['video']),
                    key: ValueKey(
                        'vimeo:${widget.lesson['id']}:${widget.lesson['video']}'),
                    resumeKey: 'certified:${widget.lesson['id']}',
                    onDuration: (seconds) => VideoDuration.remember(
                        _certifiedDurationKey(widget.lesson), seconds))
                : yt != null
                    ? YoutubePlayer(
                        controller: yt!,
                        showVideoProgressIndicator: true,
                        onEnded: (_) {
                          if (!completed && !busy) save(true);
                        })
                    : const SizedBox(
                        height: 180,
                        child: Center(child: Text('Video unavailable'))),
            space(20),
            Row(children: [
              Expanded(
                  child: ListTile(
                      leading: const Icon(Icons.description_outlined,
                          color: Colors.grey),
                      title: Text('Type',
                          style: style14Regular().copyWith(color: greyA5)),
                      subtitle: Text('VIDEO', style: style16Bold()))),
              Expanded(
                  child: ListTile(
                      leading: const Icon(Icons.download_outlined,
                          color: Colors.grey),
                      title: Text('Downloadable',
                          style: style14Regular().copyWith(color: greyA5)),
                      subtitle: Text('No', style: style16Bold())))
            ]),
            space(48),
            Row(children: [
              Expanded(
                  child:
                      Text('I have read this lesson', style: style14Regular())),
              Switch(
                  value: completed,
                  onChanged: busy || completed || (!vimeo && yt == null)
                      ? null
                      : (v) => save(v),
                  activeThumbColor: green77())
            ]),
            space(16),
            button(
                onTap: () {
                  if (!busy) {
                    if (!completed) {
                      _message(context, 'Mark this lesson as completed first.');
                      return;
                    }
                    save(true, next: true);
                  }
                },
                width: double.infinity,
                height: 52,
                text: busy ? 'Please wait…' : 'Next',
                bgColor: green77(),
                textColor: Colors.white),
            space(24),
          ])));
}

class _ExamPage extends StatefulWidget {
  const _ExamPage({required this.kind, required this.id});
  final String kind, id;
  @override
  State<_ExamPage> createState() => _ExamPageState();
}

class _ExamPageState extends State<_ExamPage> {
  late Future<Map<String, dynamic>> future;
  final Map<String, String> answers = {};
  Map<String, dynamic>? result;
  bool busy = false;
  String get path => 'exam/${widget.kind}/${widget.id}';
  @override
  void initState() {
    super.initState();
    future = _Api.request(path);
  }

  Future<void> submit(Map<String, dynamic> data) async {
    setState(() => busy = true);
    try {
      final r = await _Api.request(path, {
        'token': data['token'],
        'answers': answers.isEmpty ? <dynamic>[] : answers
      });
      if (mounted) setState(() => result = r);
    } catch (e) {
      if (mounted) _message(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
          title: Text(widget.kind == 'quiz' ? 'Module quiz' : 'Mock test')),
      body: result != null
          ? ListView(padding: const EdgeInsets.all(16), children: [
              _heading(
                  result!['is_passed'] == true ? 'Passed' : 'Keep practicing',
                  'Score ${result!['score']} / ${result!['total_marks']}'),
              const SizedBox(height: 16),
              for (final r in _list(result!['review']))
                _panel(ListTile(
                    title: Text(_text(r['question'])),
                    subtitle: Text(
                        'Your answer: ${r['selected'] ?? 'Not answered'} • Correct: ${r['correct']}\n${_text(r['explanation'])}'))),
              FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Return to course'))
            ])
          : FutureBuilder<Map<String, dynamic>>(
              future: future,
              builder: (c, s) {
                if (s.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (s.hasError) {
                  return Center(
                      child: Padding(
                          padding: const EdgeInsets.all(24),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(s.error.toString()),
                            FilledButton(
                                onPressed: () => setState(() {
                                      answers.clear();
                                      future = _Api.request(path);
                                    }),
                                child: const Text('Retry'))
                          ])));
                }
                final data = s.data!;
                final questions = _list(data['questions']);
                return ListView(padding: const EdgeInsets.all(16), children: [
                  Text('${answers.length} / ${questions.length} answered',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  for (final q in questions)
                    _panel(Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_text(q['question']),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 17)),
                              for (final entry in (q['options'] as Map).entries)
                                RadioListTile<String>(
                                    value: entry.key.toString(),
                                    groupValue: answers[q['id'].toString()],
                                    title: Text(_text(entry.value)),
                                    onChanged: busy
                                        ? null
                                        : (v) => setState(() =>
                                            answers[q['id'].toString()] = v!))
                            ]))),
                  FilledButton(
                      onPressed: busy ||
                              questions.isEmpty ||
                              answers.length != questions.length
                          ? null
                          : () => submit(data),
                      child: Text(busy ? 'Submitting…' : 'Submit answers'))
                ]);
              }));
}
