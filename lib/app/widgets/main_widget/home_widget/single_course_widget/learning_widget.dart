import 'package:webinar/app/services/user_service/quiz_service.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import 'package:image_picker/image_picker.dart' as imagePicker;
import 'package:path_provider/path_provider.dart';
import 'package:webinar/app/models/content_model.dart';
import 'package:webinar/app/models/forum_answer_model.dart';
import 'package:webinar/app/models/forum_model.dart';
import 'package:webinar/app/models/notice_model.dart';
import 'package:webinar/app/models/single_course_model.dart';
import 'package:webinar/app/pages/main_page/home_page/assignments_page/assignment_overview_page.dart';
import 'package:webinar/app/services/user_service/assignment_service.dart';
import 'package:webinar/app/models/assignment_model.dart';
import 'package:webinar/app/pages/main_page/home_page/certificates_page/certificates_page.dart';
import 'package:webinar/app/pages/main_page/home_page/quizzes_page/quiz_page.dart';
import 'package:webinar/app/pages/main_page/home_page/single_course_page/forum_page/search_forum_page.dart';
import 'package:webinar/app/pages/main_page/home_page/single_course_page/single_content_page/single_content_page.dart';
import 'package:webinar/app/services/user_service/forum_service.dart';
import 'package:webinar/common/enums/error_enum.dart';
import 'package:webinar/config/styles.dart';
import 'package:webinar/common/utils/video_duration.dart';

import '../../../../../common/common.dart';
import '../../../../../common/components.dart';
import '../../../../../common/utils/app_text.dart';
import '../../../../../common/utils/date_formater.dart';
import '../../../../../config/assets.dart';
import '../../../../../config/colors.dart';
import '../../../../models/can_model.dart';

class LearningWidget {
  static Future<void> openAssignment(int? assignmentId) async {
    if (assignmentId == null) {
      showSnackBar(ErrorEnum.error, 'Assignment is unavailable.');
      return;
    }
    final assignment = await AssignmentService.getAssignment(assignmentId);
    if (assignment == null) {
      showSnackBar(ErrorEnum.error,
          'Unable to open this assignment. Check your course access and connection.');
      return;
    }
    await nextRoute(AssignmentOverviewPage.pageName,
        arguments: [assignment, true]);
  }

  // Curriculum presentation shared by the Learning screen. Volume is not
  // meaningful lesson metadata, so lessons use an explicit content-type label.
  static bool isVideo(ContentItem item) {
    if (item.type != 'file') return false;
    final storage = (item.storage ?? '').toLowerCase().trim();
    final type = (item.fileType ?? '').toLowerCase().trim();
    return storage == 'youtube' ||
        storage == 'vimeo' ||
        const <String>[
          'mp4',
          'mkv',
          'avi',
          'mov',
          'wmv',
          'avchd',
          'flv',
          'f4v',
          'swf',
          'mpeg-2',
          'webm',
          'video'
        ].contains(type);
  }

  static String? videoSummary(Iterable<ContentItem> items) =>
      VideoDuration.summary(items.where(isVideo).map((item) =>
          VideoDuration.resolve(
              VideoDuration.regularKey(item.id, item.createdAt),
              item.videoDurationSeconds)));

  static IconData curriculumIcon(ContentItem item) {
    switch (item.type) {
      case 'assignment':
        return Icons.assignment_turned_in_outlined;
      case 'text_lesson':
        return Icons.article_outlined;
      case 'quiz':
        return Icons.quiz_outlined;
      case 'session':
        return Icons.videocam_outlined;
      case 'file':
        final extension = (item.fileType ?? '').toLowerCase().trim();
        if (extension == 'pdf') return Icons.picture_as_pdf_outlined;
        if (<String>['jpg', 'jpeg', 'png', 'webp', 'gif'].contains(extension)) {
          return Icons.image_outlined;
        }
        if (<String>['doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'zip']
            .contains(extension)) {
          return Icons.insert_drive_file_outlined;
        }
        return isVideo(item)
            ? Icons.play_circle_outline_rounded
            : Icons.insert_drive_file_outlined;
      default:
        return Icons.menu_book_outlined;
    }
  }

  static String curriculumLabel(ContentItem item, {bool showDuration = false}) {
    switch (item.type) {
      case 'assignment':
        return 'Assignment · View & submit';
      case 'text_lesson':
        return 'Reading lesson';
      case 'quiz':
        return 'Quiz · ${item.questionCount ?? 0} questions';
      case 'session':
        return 'Live session';
      case 'file':
        final extension = (item.fileType ?? '').toLowerCase().trim();
        if (extension == 'pdf') return 'PDF resource';
        if (<String>['jpg', 'jpeg', 'png', 'webp', 'gif'].contains(extension)) {
          return 'Image resource';
        }
        if (<String>['doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'zip']
            .contains(extension)) {
          return 'Downloadable resource';
        }
        if (isVideo(item)) {
          if (!showDuration) return 'Video lesson';
          final seconds = VideoDuration.resolve(
              VideoDuration.regularKey(item.id, item.createdAt),
              item.videoDurationSeconds);
          return seconds == null
              ? 'Video lesson'
              : 'Video lesson · ${VideoDuration.format(seconds)}';
        }
        return 'Course resource';
      default:
        return 'Course content';
    }
  }

  static Color curriculumColor(ContentItem item) {
    switch (item.type) {
      case 'assignment':
        return const Color(0xFF6B49BC);
      case 'text_lesson':
        return const Color(0xFFCE7B20);
      case 'quiz':
        return const Color(0xFF07948C);
      case 'session':
        return const Color(0xFF3369D1);
      case 'file':
        return const Color(0xFF179567);
      default:
        return const Color(0xFF0D3CCF);
    }
  }

  static Widget assignmentsPage(
      List<ContentModel> chapters, List<AssignmentModel> studentAssignments) {
    final assignments = <int, String>{};
    for (final chapter in chapters) {
      for (final item in chapter.items ?? <ContentItem>[]) {
        if (item.type == 'assignment' && item.id != null) {
          assignments[item.id!] = item.title?.trim().isNotEmpty == true
              ? item.title!
              : 'Assignment #${item.id}';
        }
      }
    }
    for (final item in studentAssignments) {
      if (item.id != null) {
        assignments[item.id!] = item.title?.trim().isNotEmpty == true
            ? item.title!
            : 'Assignment #${item.id}';
      }
    }

    if (assignments.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.assignment_outlined,
                  color: Color(0xFF8998B5), size: 48),
              SizedBox(height: 16),
              Text('No assignments yet',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              SizedBox(height: 6),
              Text('Assignments published for this course will appear here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF74809A), height: 1.4)),
            ],
          ),
        ),
      );
    }

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
          child: Row(
            children: <Widget>[
              const Text('Your assignments',
                  style: TextStyle(
                      color: Color(0xFF182642),
                      fontSize: 18,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('${assignments.length} total',
                  style: const TextStyle(color: Color(0xFF74809A))),
            ],
          ),
        ),
        ...assignments.entries.map((entry) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE6EBF4)),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                      color: Color(0x080E2550),
                      blurRadius: 16,
                      offset: Offset(0, 5)),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => openAssignment(entry.key),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0EAFE),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.assignment_turned_in_outlined,
                              size: 25, color: Color(0xFF6B49BC)),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(entry.value,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF182642),
                                  )),
                              const SizedBox(height: 5),
                              const Text('View instructions & submit',
                                  style: TextStyle(
                                      fontSize: 12, color: Color(0xFF74809A))),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.chevron_right_rounded,
                            color: Color(0xFF8795AD)),
                      ],
                    ),
                  ),
                ),
              ),
            )),
      ],
    );
  }

  static Future<void> openLesson(List<ContentModel> contents, int courseId,
      int chapterIndex, int lessonIndex, Function getNewData,
      {bool previewOnly = false}) async {
    final chapter = contents[chapterIndex];
    final item = chapter.items![lessonIndex];
    if (previewOnly &&
        (item.accessibility != 'free' ||
            item.can?.view != true ||
            item.type == 'assignment' ||
            item.type == 'quiz')) {
      closeSnackBar();
      showSnackBar(
          ErrorEnum.alert, 'Enroll in this course to unlock this lesson.');
      return;
    }
    // Retain the original sequential-access restrictions for each chapter.
    for (var previousChapter = 0;
        previousChapter < chapterIndex;
        previousChapter++) {
      if (contents[previousChapter].checkAllContentsPass == 1) {
        for (final previousItem
            in contents[previousChapter].items ?? <ContentItem>[]) {
          if (previousItem.authHasRead == false) {
            closeSnackBar();
            showSnackBar(ErrorEnum.error, appText.accessDenied,
                desc: appText.accessDeniedDesc);
            return;
          }
        }
      }
    }
    if (item.type == 'assignment') {
      await openAssignment(item.id);
      getNewData();
    } else if (item.type == 'quiz') {
      await QuizService.openCourseQuiz(item.id);
      getNewData();
    } else {
      final previousLink =
          lessonIndex > 0 ? chapter.items![lessonIndex - 1].link : null;
      await nextRoute(SingleContentPage.pageName, arguments: [
        item,
        courseId,
        previousLink,
        previewOnly ? 0 : lessonIndex,
        previewOnly ? <ContentItem>[item] : chapter.items!,
      ]);
      getNewData();
    }
  }

  static Widget contentPage(List<ContentModel> contents, int courseId,
      Function setState, Function getNewData,
      {bool previewOnly = false}) {
    if (contents.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Text('No lessons have been published yet.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF74809A))),
        ),
      );
    }

    final totalLessons = contents.fold<int>(
        0, (total, chapter) => total + (chapter.items?.length ?? 0));
    final courseVideoSummary = videoSummary(
        contents.expand((chapter) => chapter.items ?? <ContentItem>[]));

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
          child: Row(
            children: <Widget>[
              const Text('Course curriculum',
                  style: TextStyle(
                      color: Color(0xFF182642),
                      fontSize: 18,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('$totalLessons items',
                  style:
                      const TextStyle(fontSize: 13, color: Color(0xFF74809A))),
            ],
          ),
        ),
        if (courseVideoSummary != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Row(children: [
              const Icon(Icons.schedule_outlined,
                  size: 18, color: Color(0xFF0D3CCF)),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(courseVideoSummary,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF182642)))),
            ]),
          ),
        ...List<Widget>.generate(contents.length, (index) {
          final chapter = contents[index];
          final items = chapter.items ?? <ContentItem>[];
          final completed =
              items.where((item) => item.authHasRead == true).length;
          final chapterVideoSummary = videoSummary(items);
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE6EBF4)),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                    color: Color(0x080E2550),
                    blurRadius: 18,
                    offset: Offset(0, 5)),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      chapter.isOpen = !chapter.isOpen;
                      setState();
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 46,
                            height: 46,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEDF2FF),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text('${index + 1}'.padLeft(2, '0'),
                                style: const TextStyle(
                                    color: Color(0xFF0D3CCF),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800)),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(chapter.title ?? 'Chapter ${index + 1}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      height: 1.3,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF182642),
                                    )),
                                const SizedBox(height: 6),
                                Text(
                                  '${items.length} ${items.length == 1 ? 'item' : 'items'}'
                                  '${completed > 0 ? '  ·  $completed completed' : ''}',
                                  style: const TextStyle(
                                      fontSize: 12, color: Color(0xFF74809A)),
                                ),
                                if (chapterVideoSummary != null) ...[
                                  const SizedBox(height: 4),
                                  Text(chapterVideoSummary,
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF0D3CCF))),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          AnimatedRotation(
                            duration: const Duration(milliseconds: 220),
                            turns: chapter.isOpen ? .5 : 0,
                            child: const Icon(Icons.keyboard_arrow_down_rounded,
                                color: Color(0xFF536581)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                AnimatedCrossFade(
                  firstChild: const SizedBox(width: double.infinity),
                  secondChild: Column(
                    children: <Widget>[
                      const Divider(
                          height: 1, thickness: 1, color: Color(0xFFF0F2F7)),
                      if (items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 22),
                          child: Text('Lessons coming soon',
                              style: TextStyle(color: Color(0xFF74809A))),
                        ),
                      ...List<Widget>.generate(items.length, (i) {
                        final item = items[i];
                        final accent = curriculumColor(item);
                        final previewLocked = previewOnly &&
                            (item.accessibility != 'free' ||
                                item.can?.view != true ||
                                item.type == 'quiz' ||
                                item.type == 'assignment');
                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => openLesson(
                                contents, courseId, index, i, getNewData,
                                previewOnly: previewOnly),
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 13, 16, 13),
                              child: Row(
                                children: <Widget>[
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: .11),
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                    alignment: Alignment.center,
                                    child: Icon(curriculumIcon(item),
                                        size: 22, color: accent),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(item.title ?? 'Untitled lesson',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                fontSize: 14,
                                                height: 1.35,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF182642))),
                                        const SizedBox(height: 5),
                                        Text(
                                            curriculumLabel(item,
                                                showDuration: true),
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: accent,
                                                fontWeight: FontWeight.w500)),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  previewLocked
                                      ? const Icon(Icons.lock_outline_rounded,
                                          size: 21, color: Color(0xFFA1ACBF))
                                      : item.authHasRead == true
                                          ? const Icon(
                                              Icons.check_circle_rounded,
                                              size: 21,
                                              color: Color(0xFF179567))
                                          : const Icon(
                                              Icons.chevron_right_rounded,
                                              size: 24,
                                              color: Color(0xFFA1ACBF)),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 3),
                    ],
                  ),
                  crossFadeState: chapter.isOpen
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  duration: const Duration(milliseconds: 230),
                  sizeCurve: Curves.easeInOut,
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  static Widget quizezPage(SingleCourseModel? courseData) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: padding(),
      child: Column(
        children: [
          space(8),
          ...List.generate(courseData!.quizzes.length, (i) {
            return horizontalChapterItem(
                green77(),
                AppAssets.shieldSvg,
                courseData.quizzes[i].title ?? '',
                '${courseData.quizzes[i].questionCount} ${appText.questions} | ${courseData.quizzes[i].time} ${appText.min}',
                () {
              nextRoute(QuizPage.pageName,
                  arguments: [courseData.quizzes[i].id]);
            }, isFixWidth: true);
          })
        ],
      ),
    );
  }

  static Widget certificates(SingleCourseModel? courseData) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: padding(),
      child: Column(
        children: [
          space(8),
          ...List.generate(courseData!.certificates.length, (i) {
            return horizontalChapterItem(
                orange50,
                AppAssets.certificates2Svg,
                courseData.certificates[i].title ?? '',
                timeStampToDate(
                    (courseData.certificates[i].createdAt ?? 0) * 1000), () {
              nextRoute(CertificatesPage.pageName);
            }, isFixWidth: true);
          }),
        ],
      ),
    );
  }

  static Widget notices(List<NoticeModel> noticesData) {
    Color checkColor(String type) {
      switch (type) {
        case 'danger':
          return red49;

        case 'warning':
          return yellow29;

        case 'info':
          return blueFE;

        case 'success':
          return green77();

        case 'neutral':
          return greyE7;

        default:
          return green77();
      }
    }

    String checkIcon(String icon) {
      switch (icon) {
        case 'danger':
          return AppAssets.dangerSvg;

        case 'warning':
          return AppAssets.infoCircleSvg;

        case 'info':
          return AppAssets.infoSquareSvg;

        case 'success':
          return AppAssets.checkCircleSvg;

        case 'neutral':
          return AppAssets.moreCircleSvg;

        default:
          return AppAssets.dangerSvg;
      }
    }

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: padding(),
      child: Column(
        children: [
          space(8),
          ...List.generate(noticesData.length, (i) {
            return horizontalNoticesItem(
              checkColor(noticesData[i].color!),
              checkIcon(noticesData[i].color!),
              noticesData[i].title ?? '',
              noticesData[i].creator?.fullName ?? '',
              timeStampToDate((noticesData[i].createdAt ?? 0) * 1000),
              () {
                noticeDetails(noticesData[i]);
              },
            );
          }),
        ],
      ),
    );
  }

  static Widget forum(ForumModel? forumData, Function(int index) changeState,
      Function onRefreshData) {
    return RefreshIndicator(
      onRefresh: () async {
        await onRefreshData();
      },
      color: green77(),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: forumData?.forums?.isEmpty ?? true
            ? Center(
                child: Padding(
                padding: EdgeInsets.only(top: getSize().height * .2),
                child: emptyState(AppAssets.commentsEmptyStateSvg,
                    appText.noQuestion, appText.noQuestionDesc),
              ))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  space(8),

                  // info box
                  SizedBox(
                    width: getSize().width,
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      scrollDirection: Axis.horizontal,
                      padding: padding(),
                      child: Row(
                        children: [
                          dashboardInfoBox(
                              orange50,
                              AppAssets.questionmarkSvg,
                              forumData?.questionsCount?.toString() ?? '-',
                              appText.questions,
                              () {},
                              height: 145),
                          space(0, width: 16),
                          dashboardInfoBox(
                              green50,
                              AppAssets.tickSquareSvg,
                              forumData?.resolvedCount?.toString() ?? '-',
                              appText.resolved,
                              () {},
                              height: 145),
                          space(0, width: 16),
                          dashboardInfoBox(
                              blueFE,
                              AppAssets.moreCircleSvg,
                              forumData?.openQuestionsCount?.toString() ?? '-',
                              appText.openQuestions,
                              () {},
                              height: 145),
                          space(0, width: 16),
                          dashboardInfoBox(
                              green50,
                              AppAssets.chatMoreSvg,
                              forumData?.commentsCount?.toString() ?? '-',
                              appText.answers,
                              () {},
                              height: 145),
                          space(0, width: 16),
                          dashboardInfoBox(
                              blue64(),
                              AppAssets.provideresSvg,
                              forumData?.activeUsersCount?.toString() ?? '-',
                              appText.activeUsers,
                              () {},
                              height: 145),
                        ],
                      ),
                    ),
                  ),

                  space(20),

                  // questions
                  SizedBox(
                      width: getSize().width,
                      child: Padding(
                        padding: padding(),
                        child: Column(
                          children: [
                            ...List.generate(forumData?.forums?.length ?? 0,
                                (index) {
                              return forumQuestionItem(
                                  forumData!.forums![index], () {
                                changeState(index);
                              });
                            }),
                            space(120),
                          ],
                        ),
                      ))
                ],
              ),
      ),
    );
  }

  static noticeDetails(NoticeModel notice) {
    baseBottomSheet(
        child: Padding(
      padding: padding(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          space(24),

          Text(
            notice.title ?? '',
            style: style16Bold(),
          ),

          space(18),

          // user info
          Container(
            width: getSize().width,
            padding: padding(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              border: Border.all(
                color: greyE7,
              ),
              borderRadius: borderRadius(),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: borderRadius(radius: 60),
                  child: fadeInImage(notice.creator?.avatar ?? '', 40, 40),
                ),
                space(0, width: 5),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appText.postedBy,
                        style: style10Regular().copyWith(color: greyB2),
                      ),
                      space(3),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            notice.creator?.fullName ?? '',
                            style: style14Bold(),
                          ),
                          Text(
                            timeStampToDate((notice.createdAt ?? 0) * 1000),
                            style: style10Regular().copyWith(color: greyB2),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              ],
            ),
          ),

          space(16),

          HtmlWidget(
            notice.message ?? '',
            textStyle: style14Regular().copyWith(color: greyA5),
          ),

          space(16),

          button(
              onTap: backRoute,
              width: getSize().width,
              height: 52,
              text: appText.close,
              bgColor: green77(),
              textColor: Colors.white),

          space(26),
        ],
      ),
    ));
  }

  static forumSearchSheet(int courseId) {
    TextEditingController searchController = TextEditingController();
    FocusNode searchNode = FocusNode();

    baseBottomSheet(child: Builder(
      builder: (context) {
        return Padding(
          padding: padding(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              space(20),
              Text(
                appText.searchInCourseForum,
                style: style16Bold(),
              ),
              space(16),
              input(searchController, searchNode, appText.search,
                  isBorder: true, iconPathLeft: AppAssets.searchSvg),
              space(24),
              button(
                  onTap: () {
                    if (searchController.text.trim().isNotEmpty) {
                      backRoute();
                      nextRoute(SearchForumPage.pageName,
                          arguments: [searchController.text.trim(), courseId]);
                    }
                  },
                  width: getSize().width,
                  height: 52,
                  text: appText.search,
                  bgColor: green77(),
                  textColor: Colors.white),
              space(28),
            ],
          ),
        );
      },
    ));
  }

  static Future forumOptionSheet(Can can, bool isPin, Function onTapPin,
      Function onTapMarkAsResolved, Function onTapEdit) async {
    return await baseBottomSheet(child: Builder(
      builder: (context) {
        return Padding(
          padding: padding(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              space(20),
              Text(
                appText.options,
                style: style16Bold(),
              ),
              if (can.pin ?? false) ...{
                space(28),
                GestureDetector(
                  onTap: () {
                    onTapPin();
                    backRoute();
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SvgPicture.asset(AppAssets.bookmarkLineSvg,
                          colorFilter: const ColorFilter.mode(
                              Colors.black, BlendMode.srcIn)),
                      space(0, width: 8),
                      Text(
                        isPin ? appText.unpin : appText.pin,
                        style: style16Regular(),
                      )
                    ],
                  ),
                ),
              },
              if (can.resolve ?? false) ...{
                space(28),
                GestureDetector(
                  onTap: () {
                    backRoute();

                    onTapMarkAsResolved();
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SvgPicture.asset(AppAssets.tickLineSvg,
                          colorFilter: const ColorFilter.mode(
                              Colors.black, BlendMode.srcIn)),
                      space(0, width: 8),
                      Text(
                        appText.markAsResolved,
                        style: style16Regular(),
                      )
                    ],
                  ),
                ),
              },
              if (can.update ?? false) ...{
                space(28),
                GestureDetector(
                  onTap: () {
                    backRoute();

                    onTapEdit();
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SvgPicture.asset(AppAssets.editSvg,
                          colorFilter: const ColorFilter.mode(
                              Colors.black, BlendMode.srcIn)),
                      space(0, width: 8),
                      Text(
                        appText.edit,
                        style: style16Regular(),
                      )
                    ],
                  ),
                ),
              },
              space(50),
            ],
          ),
        );
      },
    ));
  }

  static Future forumNewQuestionSheet(int courseId) async {
    TextEditingController titleController = TextEditingController();
    FocusNode titleNode = FocusNode();

    TextEditingController descController = TextEditingController();
    FocusNode descNode = FocusNode();

    // ignore: unused_local_variable
    File? attachment;
    bool isLoading = false;

    return await baseBottomSheet(child: Builder(
      builder: (context) {
        return Padding(
          padding: padding(),
          child: StatefulBuilder(builder: (context, state) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                space(20),
                Text(
                  appText.newQuestion,
                  style: style16Bold(),
                ),
                space(16),
                input(titleController, titleNode, appText.title,
                    isBorder: true, iconPathLeft: AppAssets.profileSvg),
                space(12),
                descriptionInput(
                  descController,
                  descNode,
                  appText.description,
                  isBorder: true,
                ),
                space(16),
                Row(
                  children: [
                    button(
                        onTap: () async {
                          final imagePicker.ImagePicker picker =
                              imagePicker.ImagePicker();
                          final imagePicker.XFile? image =
                              await picker.pickImage(
                                  source: imagePicker.ImageSource.gallery);

                          if (image != null) {
                            Directory appDocDir =
                                await getApplicationDocumentsDirectory();
                            String address =
                                '${appDocDir.path}/${DateTime.now().millisecond}.jpg';

                            var result =
                                await FlutterImageCompress.compressAndGetFile(
                              File(image.path).path,
                              address,
                              quality: 75,
                              minWidth: 700,
                            );

                            attachment = File(result!.path);
                          }
                        },
                        width: 52,
                        height: 52,
                        text: '',
                        bgColor: Colors.white,
                        textColor: green77(),
                        iconPath: AppAssets.attachmentSvg,
                        borderColor: green77()),
                    space(0, width: 16),
                    Expanded(
                        child: button(
                            onTap: () async {
                              if (titleController.text.trim().isNotEmpty &&
                                  descController.text.trim().isNotEmpty) {
                                state(() {
                                  isLoading = true;
                                });

                                bool res = await ForumService.newQuestion(
                                    courseId,
                                    titleController.text.trim(),
                                    descController.text.trim(),
                                    attachment);

                                if (res) {
                                  backRoute(arguments: true);
                                }

                                state(() {
                                  isLoading = false;
                                });
                              }
                            },
                            width: getSize().width,
                            height: 52,
                            text: appText.send,
                            bgColor: green77(),
                            textColor: Colors.white,
                            isLoading: isLoading)),
                  ],
                ),
                space(28),
              ],
            );
          }),
        );
      },
    ));
  }

  static Future forumReplaySheet(Forums? question,
      {bool isEdit = false, ForumAnswerModel? answer}) async {
    TextEditingController descController = TextEditingController();
    FocusNode descNode = FocusNode();

    bool isLoading = false;

    if (isEdit) {
      descController.text = answer?.description ?? '';
    }

    return await baseBottomSheet(child: StatefulBuilder(
      builder: (context, state) {
        return Padding(
          padding: padding(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              space(20),
              Text(
                appText.reply,
                style: style16Bold(),
              ),
              space(16),
              descriptionInput(
                descController,
                descNode,
                appText.description,
                isBorder: true,
              ),
              space(16),
              Center(
                child: button(
                    onTap: () async {
                      if (isEdit) {
                        isLoading = true;
                        state(() {});

                        bool res = await ForumService.updateAnswer(
                            answer!.id!, descController.text.trim());

                        isLoading = false;
                        state(() {});

                        if (res) {
                          backRoute(arguments: true);
                        }
                      } else {
                        isLoading = true;
                        state(() {});

                        bool res = await ForumService.setAnswer(
                            question!.id!, descController.text.trim());

                        isLoading = false;
                        state(() {});

                        if (res) {
                          backRoute(arguments: true);
                        }
                      }
                    },
                    width: getSize().width,
                    height: 52,
                    text: isEdit ? appText.edit : appText.reply,
                    bgColor: green77(),
                    textColor: Colors.white,
                    isLoading: isLoading),
              ),
              space(28),
            ],
          ),
        );
      },
    ));
  }
}
