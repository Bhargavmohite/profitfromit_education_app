import 'package:flutter/material.dart';
import 'package:webinar/common/utils/video_duration.dart';
import 'package:webinar/app/models/content_model.dart';
import 'package:webinar/app/models/assignment_model.dart';
import 'package:webinar/app/services/user_service/assignment_service.dart';
import 'package:webinar/app/models/forum_model.dart';
import 'package:webinar/app/models/single_course_model.dart';
import 'package:webinar/app/services/guest_service/course_service.dart';
import 'package:webinar/app/services/user_service/forum_service.dart';
import 'package:webinar/app/widgets/main_widget/home_widget/single_course_widget/learning_widget.dart';
import 'package:webinar/common/common.dart';
import 'package:webinar/common/components.dart';
import 'package:webinar/config/assets.dart';

import '../../../../../common/utils/app_text.dart';
import '../../../../../config/colors.dart';
import '../../../../models/notice_model.dart';

/// Route payload for overview taps and incoming lesson links. Older callers
/// can still pass a SingleCourseModel directly.
class LearningPageArguments {
  final SingleCourseModel course;
  final int? lessonId;
  final String? lessonType;
  final bool autoOpen;
  final int initialTab;
  const LearningPageArguments(
      {required this.course,
      this.lessonId,
      this.lessonType,
      this.autoOpen = false,
      this.initialTab = 0});
}

class LearningPage extends StatefulWidget {
  static const String pageName = '/learning-page';

  const LearningPage({super.key});

  @override
  State<LearningPage> createState() => _LearningPageState();
}

class _LearningPageState extends State<LearningPage>
    with TickerProviderStateMixin {
  SingleCourseModel? courseData;
  late TabController tabController;
  bool _tabsInitialized = false;
  LearningPageArguments? _entry;
  bool get _previewOnly => courseData?.authHasBought != true;

  int currentTab = 0;

  List<NoticeModel> noticesData = [];

  ForumModel? forumData;
  bool isShowForumButton = false;

  List<ContentModel> contents = [];
  List<AssignmentModel> courseAssignments = [];
  bool isContentLoading = true;

  List<Tab> tabList = [];

  @override
  void initState() {
    super.initState();
    debugPrint("Learning Page");

    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      if (!mounted) return;
      final args = ModalRoute.of(context)?.settings.arguments;
      _entry = args is LearningPageArguments ? args : null;
      courseData = _entry?.course ?? (args is SingleCourseModel ? args : null);
      if (courseData?.id == null || courseData?.can?.view != true) {
        Navigator.maybePop(context);
        return;
      }

      _loadInitialData();
    });
  }

  Future<void> _loadInitialData() async {
    try {
      await Future.wait([
        getContentData(),
        if (!_previewOnly) ...[
          getNoticesData(),
          getForumData(),
          getCourseAssignmentsData(),
        ],
      ]);
    } catch (error) {
      debugPrint('Learning page: partial content load failed: $error');
    }
    if (!mounted) return;
    isContentLoading = false;

    tabList = [
      Tab(
        text: appText.content,
        height: 32,
      ),
      if (!_previewOnly) const Tab(text: 'Assignments', height: 32),
      if (!_previewOnly && (courseData?.quizzes.isNotEmpty ?? false)) ...{
        Tab(
          text: appText.quizzes,
          height: 32,
        ),
      },
      if (!_previewOnly && (courseData?.certificates.isNotEmpty ?? false)) ...{
        Tab(
          text: appText.certificates,
          height: 32,
        ),
      },
      if (!_previewOnly && noticesData.isNotEmpty) ...{
        Tab(
          text: appText.notices,
          height: 32,
        ),
      },
      if (!_previewOnly && courseData?.forum == 1) ...{
        Tab(
          text: appText.forum,
          height: 32,
        ),
      }
    ];

    final initial = _entry?.initialTab ?? 0;
    tabController = TabController(
        length: tabList.length,
        vsync: this,
        initialIndex: initial >= 0 && initial < tabList.length ? initial : 0);
    _tabsInitialized = true;
    tabController.addListener(_syncForumButton);
    int? targetChapter;
    int? targetIndex;
    final entry = _entry;
    if (entry != null && entry.lessonId != null) {
      for (var c = 0; c < contents.length; c++) {
        final items = contents[c].items ?? <ContentItem>[];
        final i = items.indexWhere((item) =>
            item.id == entry.lessonId &&
            (entry.lessonType == null || item.type == entry.lessonType));
        if (i >= 0) {
          contents[c].isOpen = true;
          targetChapter = c;
          targetIndex = i;
          break;
        }
      }
    }
    setState(() {});
    if (entry?.autoOpen == true) {
      final c = targetChapter;
      final i = targetIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
        if (c == null || i == null || contents[c].items![i].can?.view != true) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('This lesson is not available.'),
          ));
          return;
        }
        LearningWidget.openLesson(contents, courseData!.id!, c, i,
            () => getContentData(canOffLoading: true),
            previewOnly: _previewOnly);
      });
    }
  }

  void _syncForumButton() {
    if (!_tabsInitialized || !mounted) return;
    final showForum = tabList[tabController.index].text == appText.forum;
    if (isShowForumButton != showForum) {
      setState(() => isShowForumButton = showForum);
    }
  }

  @override
  void dispose() {
    if (_tabsInitialized) {
      tabController.removeListener(_syncForumButton);
      tabController.dispose();
    }
    super.dispose();
  }

  onChangeTab(int i) {
    setState(() {
      currentTab = i;
    });
  }

  Future getContentData({bool canOffLoading = false}) async {
    if (!mounted) return;
    final hadContent = contents.isNotEmpty;
    final openedIndices = <int>{
      for (var i = 0; i < contents.length; i++)
        if (contents[i].isOpen) i,
    };
    // Keep current chapter list and progress visible while synchronizing.
    if (!hadContent) setState(() => isContentLoading = true);
    try {
      await VideoDuration.load();
      if (!mounted) return;
      final loaded = await CourseService.getContent(courseData!.id!);
      if (!mounted) return;
      for (var i = 0; i < loaded.length; i++) {
        // Some API courses expose a file without a chapter wrapper.
        final standalone = loaded[i].standaloneItem;
        if (loaded[i].items == null && standalone != null) {
          loaded[i].items = <ContentItem>[standalone];
        }
        // Keep expanded chapters expanded when returning from a lesson.
        loaded[i].isOpen = hadContent ? openedIndices.contains(i) : i == 0;
      }
      contents = loaded;
    } catch (error) {
      debugPrint('Learning page: failed to refresh curriculum: $error');
    } finally {
      if (mounted && (canOffLoading || _tabsInitialized)) {
        setState(() => isContentLoading = false);
      }
    }
  }

  Future<void> getCourseAssignmentsData() async {
    // The API gives us purchased assignments. Chapter items are still the
    // primary source so assignments remain visible if this call fails.
    final all = await AssignmentService.getAssignments();
    if (!mounted) return;
    final courseId = courseData?.id;
    final title = courseData?.title?.trim().toLowerCase();
    courseAssignments = all.where((assignment) {
      if (assignment.webinarId != null && courseId != null) {
        return assignment.webinarId == courseId;
      }
      return title != null &&
          title.isNotEmpty &&
          assignment.webinarTitle?.trim().toLowerCase() == title;
    }).toList();
  }

  Future getNoticesData() async {
    noticesData = await CourseService.getNotices(courseData!.id!);
    if (mounted) setState(() {});
  }

  Future getForumData() async {
    forumData = await ForumService.getForumData(courseData!.id!, '');
    if (mounted) setState(() {});
  }

  static const Color _brand = Color(0xFF0D3CCF);
  static const Color _ink = Color(0xFF182642);
  static const Color _muted = Color(0xFF74809A);
  static const Color _background = Color(0xFFF5F7FC);

  Widget _buildTabs() {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 15, 18, 0),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8EDF6)),
      ),
      child: TabBar(
        controller: tabController,
        onTap: onChangeTab,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        dividerColor: Colors.transparent,
        labelPadding: const EdgeInsets.symmetric(horizontal: 16),
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: _brand,
          borderRadius: BorderRadius.circular(12),
        ),
        labelColor: Colors.white,
        unselectedLabelColor: _muted,
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        unselectedLabelStyle:
            const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        tabs: tabList,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return directionality(
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          toolbarHeight: 62,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          leading: IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            color: _ink,
            onPressed: () => Navigator.maybePop(context),
          ),
          title: const Text('Course Learning',
              style: TextStyle(
                  color: _ink, fontWeight: FontWeight.w700, fontSize: 18)),
        ),
        body: courseData == null
            ? const Center(child: CircularProgressIndicator(color: _brand))
            : Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: isContentLoading || !_tabsInitialized
                        ? const Center(
                            child: CircularProgressIndicator(color: _brand))
                        : Column(
                            children: <Widget>[
                              _buildTabs(),
                              const SizedBox(height: 5),
                              Expanded(
                                child: TabBarView(
                                  controller: tabController,
                                  children: <Widget>[
                                    LearningWidget.contentPage(
                                        contents, courseData!.id!, () {
                                      setState(() {});
                                    }, () {
                                      getContentData(canOffLoading: true);
                                    }, previewOnly: _previewOnly),
                                    if (!_previewOnly)
                                      LearningWidget.assignmentsPage(
                                          contents, courseAssignments),
                                    if (!_previewOnly &&
                                        (courseData?.quizzes.isNotEmpty ??
                                            false))
                                      LearningWidget.quizezPage(courseData),
                                    if (!_previewOnly &&
                                        (courseData?.certificates.isNotEmpty ??
                                            false))
                                      LearningWidget.certificates(courseData),
                                    if (!_previewOnly && noticesData.isNotEmpty)
                                      LearningWidget.notices(noticesData),
                                    if (!_previewOnly && courseData?.forum == 1)
                                      LearningWidget.forum(forumData, (i) {
                                        setState(() {});
                                        ForumService.pin(
                                                forumData!.forums![i].id!)
                                            .then((value) => getForumData());
                                      }, () async {
                                        await getForumData();
                                      }),
                                  ],
                                ),
                              ),
                            ],
                          ),
                  ),
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    bottom: isShowForumButton ? 0 : -160,
                    child: Container(
                      width: getSize().width,
                      padding: const EdgeInsets.only(
                          left: 20, right: 20, top: 20, bottom: 30),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: <BoxShadow>[
                          boxShadow(Colors.black.withValues(alpha: .1),
                              blur: 15, y: -3),
                        ],
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(24)),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: button(
                              onTap: () async {
                                final result =
                                    await LearningWidget.forumNewQuestionSheet(
                                        courseData!.id!);
                                if (result == true) getForumData();
                              },
                              width: getSize().width,
                              height: 52,
                              text: appText.leaveAComment,
                              bgColor: green77(),
                              textColor: Colors.white,
                            ),
                          ),
                          if (forumData?.forums?.isNotEmpty ??
                              false) ...<Widget>[
                            space(0, width: 14),
                            button(
                              onTap: () {
                                LearningWidget.forumSearchSheet(
                                    courseData!.id!);
                              },
                              width: 52,
                              height: 52,
                              text: '',
                              bgColor: greyF8,
                              textColor: Colors.white,
                              iconPath: AppAssets.search2Svg,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
