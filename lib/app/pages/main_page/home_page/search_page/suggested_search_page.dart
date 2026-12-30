import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:webinar/app/models/blog_model.dart';
import 'package:webinar/app/pages/main_page/blog_page/details_blog_page.dart';
import 'package:webinar/app/pages/main_page/categories_page/certified_courses_page.dart';
import 'package:webinar/app/pages/main_page/home_page/single_course_page/single_course_page.dart';
import 'package:webinar/common/common.dart';
import 'package:webinar/common/data/app_data.dart';
import 'package:webinar/common/data/app_language.dart';
import 'package:webinar/common/utils/constants.dart';
import 'package:webinar/locator.dart';

const _blue = Color(0xFF0D3CCF);
const _navy = Color(0xFF101C35);
const _muted = Color(0xFF64748B);
const _background = Color(0xFFF5F7FC);

enum ContentSearchFilter { all, courses, videos, blogs }

extension _FilterDesign on ContentSearchFilter {
  String get label => switch (this) {
        ContentSearchFilter.all => 'All',
        ContentSearchFilter.courses => 'Courses',
        ContentSearchFilter.videos => 'Videos',
        ContentSearchFilter.blogs => 'Blogs',
      };
  IconData get icon => switch (this) {
        ContentSearchFilter.all => Icons.grid_view_rounded,
        ContentSearchFilter.courses => Icons.school_outlined,
        ContentSearchFilter.videos => Icons.play_circle_outline_rounded,
        ContentSearchFilter.blogs => Icons.article_outlined,
      };
  Color get color => switch (this) {
        ContentSearchFilter.all => _blue,
        ContentSearchFilter.courses => _blue,
        ContentSearchFilter.videos => const Color(0xFF087F72),
        ContentSearchFilter.blogs => const Color(0xFFB45309),
      };
}

/// Home shortcuts use the same search page, preselecting the relevant filter.
class HomeSearchFilters extends StatelessWidget {
  const HomeSearchFilters({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
        child: Row(
          children: [
            for (final filter in ContentSearchFilter.values.skip(1)) ...[
              if (filter != ContentSearchFilter.courses)
                const SizedBox(width: 8),
              Expanded(
                child: _FilterCard(
                  filter: filter,
                  selected: false,
                  onTap: () => Navigator.of(context).pushNamed(
                    SuggestedSearchPage.pageName,
                    arguments: filter,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
}

class SuggestedSearchPage extends StatefulWidget {
  static const String pageName = '/suggested-search-page';
  const SuggestedSearchPage({super.key, this.initialQuery = ''});
  final String initialQuery;

  @override
  State<SuggestedSearchPage> createState() => _SuggestedSearchPageState();
}

class _SuggestedSearchPageState extends State<SuggestedSearchPage> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  int _generation = 0;
  bool _initialized = false;
  bool _loading = false;
  bool _opening = false;
  bool _truncated = false;
  String? _error;
  ContentSearchFilter _filter = ContentSearchFilter.all;
  List<_SearchHit> _hits = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is ContentSearchFilter) _filter = args;
    _controller.text = widget.initialQuery;
    if (widget.initialQuery.trim().length >= 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchNow();
      });
    }
  }

  @override
  void dispose() {
    _generation++;
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    final generation = ++_generation;
    final query = value.trim();
    setState(() {
      _hits = [];
      _error = null;
      _truncated = false;
      _loading = query.length >= 2;
    });
    if (query.length < 2) return;
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _fetch(query, generation);
    });
  }

  void _searchNow() {
    _debounce?.cancel();
    final generation = ++_generation;
    final query = _controller.text.trim();
    if (query.length < 2) {
      _changed(query);
      return;
    }
    setState(() {
      _error = null;
      _loading = true;
      _hits = [];
      _truncated = false;
    });
    _fetch(query, generation);
  }

  Future<void> _fetch(String query, int generation) async {
    try {
      final response = await http
          .get(
            Uri.parse('${Constants.baseUrl}search').replace(queryParameters: {
              'scope': 'content',
              'search': query,
            }),
            headers: await _headers(),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw StateError('HTTP ${response.statusCode}');
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map || decoded['success'] != true) {
        throw const FormatException('Invalid search response');
      }
      final data = decoded['data'];
      if (data is! Map || data['search_version'] != 1) {
        throw const FormatException('Search backend update required');
      }
      final hits = <_SearchHit>[];
      for (final key in ['courses', 'videos', 'blogs']) {
        final rows = data[key];
        if (rows is! List) throw const FormatException('Missing results');
        for (final row in rows) {
          hits.add(_SearchHit.fromJson(Map<String, dynamic>.from(row as Map)));
        }
      }
      // Prefer exact title matches, then titles beginning with the query.
      final term = query.toLowerCase();
      int rank(_SearchHit hit) {
        final title = hit.title.toLowerCase();
        return title == term
            ? 0
            : title.startsWith(term)
                ? 1
                : 2;
      }

      hits.sort((a, b) {
        final order = rank(a).compareTo(rank(b));
        if (order != 0) return order;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });
      if (!mounted || generation != _generation) return;
      setState(() {
        _hits = hits;
        _truncated = data['truncated'] == true;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _error = error is FormatException &&
                error.message == 'Search backend update required'
            ? 'Search needs the latest server update. Please contact support.'
            : 'Unable to search. Check your connection and try again.';
      });
    }
  }

  Future<Map<String, String>> _headers() async {
    final token = await AppData.getAccessToken();
    return {
      'Accept': 'application/json',
      'x-api-key': Constants.apiKey,
      'x-locale': locator<AppLanguage>().currentLanguage.toLowerCase(),
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Future<void> _open(_SearchHit hit) async {
    if (_opening) return;
    _focus.unfocus();
    setState(() => _opening = true);
    try {
      switch (hit.kind) {
        case 'course':
          await Navigator.of(context)
              .pushNamed(SingleCoursePage.pageName, arguments: [hit.id, false]);
          break;
        case 'video':
          await Navigator.of(context).pushNamed(SingleCoursePage.pageName,
              arguments: [
                hit.courseId!,
                false,
                null,
                false,
                hit.id.toString(),
                'file'
              ]);
          break;
        case 'certified_course':
        case 'certified_video':
          await Navigator.of(context).pushNamed(SingleCoursePage.pageName,
              arguments: CertifiedCourseArguments(
                (hit.courseId ?? hit.id).toString(),
                lessonId:
                    hit.kind == 'certified_video' ? hit.id.toString() : null,
              ));
          break;
        case 'blog':
          final res = await http
              .get(
                Uri.parse('${Constants.baseUrl}blogs/${hit.id}'),
                headers: await _headers(),
              )
              .timeout(const Duration(seconds: 20));
          final json = jsonDecode(utf8.decode(res.bodyBytes));
          if (res.statusCode != 200 ||
              json is! Map ||
              json['success'] != true) {
            throw StateError('Article unavailable');
          }
          final blog = BlogModel.fromJson(
              Map<String, dynamic>.from(json['data']['blog'] as Map));
          if (!mounted) return;
          await Navigator.of(context)
              .pushNamed(DetailsBlogPage.pageName, arguments: blog);
          break;
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Unable to open this item. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  int _count(ContentSearchFilter filter) => filter == ContentSearchFilter.all
      ? _hits.length
      : _hits.where((hit) => hit.filter == filter).length;

  @override
  Widget build(BuildContext context) {
    final query = _controller.text.trim();
    final visible = _filter == ContentSearchFilter.all
        ? _hits
        : _hits.where((hit) => hit.filter == _filter).toList();
    final hasResults = !_loading && _error == null && query.length >= 2;
    return directionality(
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: _blue,
          foregroundColor: Colors.white,
          title: const Text('Search',
              style: TextStyle(fontWeight: FontWeight.w700)),
          elevation: 0,
        ),
        body: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                decoration: const BoxDecoration(
                  color: _blue,
                  borderRadius:
                      BorderRadius.vertical(bottom: Radius.circular(24)),
                ),
                child: TextField(
                  controller: _controller,
                  focusNode: _focus,
                  autofocus: widget.initialQuery.isEmpty,
                  maxLength: 100,
                  textInputAction: TextInputAction.search,
                  onChanged: _changed,
                  onSubmitted: (_) {
                    _focus.unfocus();
                    _searchNow();
                  },
                  style: const TextStyle(color: _navy, fontSize: 15),
                  decoration: InputDecoration(
                    counterText: '',
                    filled: true,
                    fillColor: Colors.white,
                    hintText: 'Search courses, videos or blogs',
                    hintStyle: const TextStyle(color: _muted, fontSize: 13),
                    prefixIcon: const Icon(Icons.search_rounded, color: _blue),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon:
                                const Icon(Icons.close_rounded, color: _muted),
                            onPressed: () {
                              _controller.clear();
                              _changed('');
                              _focus.requestFocus();
                            },
                          ),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                child: Row(
                  children: [
                    for (final filter in ContentSearchFilter.values) ...[
                      if (filter != ContentSearchFilter.all)
                        const SizedBox(width: 6),
                      Expanded(
                          child: _FilterCard(
                        filter: filter,
                        selected: _filter == filter,
                        count: hasResults ? _count(filter) : null,
                        onTap: () => setState(() => _filter = filter),
                      )),
                    ],
                  ],
                ),
              ),
              if (_loading || _opening)
                const LinearProgressIndicator(color: _blue, minHeight: 2),
              Expanded(
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(color: _blue))
                    : _error != null
                        ? _StateMessage(
                            icon: Icons.wifi_off_rounded,
                            title: 'Search unavailable',
                            text: _error!,
                            action: TextButton(
                                onPressed: _searchNow,
                                child: const Text('Retry')))
                        : query.length < 2
                            ? const _StateMessage(
                                icon: Icons.travel_explore_rounded,
                                title: 'Find your next lesson',
                                text:
                                    'Enter at least 2 characters to find courses, video lessons and articles by name.')
                            : visible.isEmpty
                                ? _StateMessage(
                                    icon: Icons.search_off_rounded,
                                    title:
                                        'No ${_filter == ContentSearchFilter.all ? 'results' : _filter.label.toLowerCase()} found',
                                    text:
                                        'Try a different name or select another filter.',
                                    action: _filter == ContentSearchFilter.all
                                        ? null
                                        : TextButton(
                                            onPressed: () => setState(() =>
                                                _filter =
                                                    ContentSearchFilter.all),
                                            child:
                                                const Text('Show all results')))
                                : ListView(
                                    keyboardDismissBehavior:
                                        ScrollViewKeyboardDismissBehavior
                                            .onDrag,
                                    padding: const EdgeInsets.fromLTRB(
                                        16, 6, 16, 24),
                                    children: [
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 12),
                                        child: Text(
                                            '${visible.length} ${visible.length == 1 ? 'result' : 'results'}',
                                            style: const TextStyle(
                                                color: _navy,
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700)),
                                      ),
                                      if (_truncated)
                                        const Padding(
                                          padding: EdgeInsets.only(bottom: 12),
                                          child: Text(
                                              'Showing limited matches. Refine your search for more specific results.',
                                              style: TextStyle(
                                                  color: _muted, fontSize: 12)),
                                        ),
                                      for (final hit in visible)
                                        _ResultCard(
                                            hit: hit,
                                            onTap: _opening
                                                ? null
                                                : () => _open(hit)),
                                    ],
                                  ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchHit {
  const _SearchHit(
      {required this.kind,
      required this.id,
      required this.title,
      required this.subtitle,
      this.image,
      this.courseId});
  final String kind;
  final int id;
  final String title;
  final String subtitle;
  final String? image;
  final int? courseId;
  ContentSearchFilter get filter => switch (kind) {
        'video' || 'certified_video' => ContentSearchFilter.videos,
        'blog' => ContentSearchFilter.blogs,
        _ => ContentSearchFilter.courses,
      };
  factory _SearchHit.fromJson(Map<String, dynamic> json) {
    final kind = json['kind'] as String;
    final id = int.parse(json['id'].toString());
    final courseId = int.tryParse(json['course_id'].toString());
    if (!['course', 'video', 'blog', 'certified_course', 'certified_video']
            .contains(kind) ||
        id <= 0 ||
        ((kind == 'video' || kind == 'certified_video') &&
            (courseId == null || courseId <= 0))) {
      throw const FormatException('Invalid search item');
    }
    return _SearchHit(
        kind: kind,
        id: id,
        title: json['title']?.toString() ?? '',
        subtitle: json['subtitle']?.toString() ?? '',
        image: json['image']?.toString(),
        courseId: courseId);
  }
}

class _FilterCard extends StatelessWidget {
  const _FilterCard(
      {required this.filter,
      required this.selected,
      required this.onTap,
      this.count});
  final ContentSearchFilter filter;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? filter.color : Colors.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                  color: selected ? filter.color : const Color(0xFFE2E8F0))),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 10),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(filter.icon,
                    size: 22, color: selected ? Colors.white : filter.color),
                const SizedBox(height: 5),
                Text(filter.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: selected ? Colors.white : _navy,
                        fontWeight: FontWeight.w600,
                        fontSize: 12)),
                if (count != null)
                  Text('$count',
                      style: TextStyle(
                          color: selected ? Colors.white : _muted,
                          fontSize: 11)),
              ]),
            ),
          ),
        ),
      );
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.hit, required this.onTap});
  final _SearchHit hit;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final filter = hit.filter;
    final fallback =
        Center(child: Icon(filter.icon, color: filter.color, size: 28));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: const BorderSide(color: Color(0xFFE2E8F0))),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Container(
                width: 68,
                height: 68,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                    color: filter.color.withValues(alpha: .08),
                    borderRadius: BorderRadius.circular(10)),
                child: hit.image == null || hit.image!.isEmpty
                    ? fallback
                    : Image.network(hit.image!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => fallback),
              ),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(
                        hit.kind.startsWith('certified')
                            ? 'CERTIFIED ${filter == ContentSearchFilter.videos ? 'VIDEO' : 'COURSE'}'
                            : filter == ContentSearchFilter.videos
                                ? 'VIDEO'
                                : filter == ContentSearchFilter.blogs
                                    ? 'BLOG'
                                    : 'COURSE',
                        style: TextStyle(
                            color: filter.color,
                            fontSize: 10,
                            letterSpacing: .6,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(hit.title,
                        style: const TextStyle(
                            color: _navy,
                            fontWeight: FontWeight.w700,
                            fontSize: 14),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis),
                    if (hit.subtitle.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(hit.subtitle,
                          style: const TextStyle(color: _muted, fontSize: 12),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                    ],
                  ])),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, color: filter.color),
            ]),
          ),
        ),
      ),
    );
  }
}

class _StateMessage extends StatelessWidget {
  const _StateMessage(
      {required this.icon,
      required this.title,
      required this.text,
      this.action});
  final IconData icon;
  final String title;
  final String text;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
                padding: const EdgeInsets.all(18),
                decoration: const BoxDecoration(
                    color: Colors.white, shape: BoxShape.circle),
                child: Icon(icon, size: 38, color: _blue)),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: _navy, fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(text,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(color: _muted, fontSize: 14, height: 1.5)),
            if (action != null) action!,
          ]),
        ),
      );
}
