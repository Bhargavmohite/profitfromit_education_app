// ignore_for_file: body_might_complete_normally_nullable, dead_null_aware_expression, depend_on_referenced_packages, unused_import

import 'dart:io';
import 'package:webinar/common/utils/video_duration.dart';

import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:webinar/app/services/tts_service/lesson_translation_service.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import 'package:html/parser.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher_string.dart' hide launchUrlString;
import 'package:webinar/common/utils/safe_url_launcher.dart';
import 'package:webinar/app/models/content_model.dart';
import 'package:webinar/app/models/note_model.dart';
import 'package:webinar/app/models/single_content_model.dart';
import 'package:webinar/app/pages/main_page/home_page/single_course_page/single_content_page/pdf_viewer_page.dart';
import 'package:webinar/app/pages/main_page/home_page/single_course_page/single_content_page/web_view_page.dart';
import 'package:webinar/app/services/guest_service/course_service.dart';
import 'package:webinar/app/services/user_service/personal_note_service.dart';
import 'package:webinar/app/widgets/main_widget/home_widget/single_course_widget/pod_video_player.dart';
import 'package:webinar/common/common.dart';
import 'package:webinar/common/components.dart';
import 'package:webinar/common/data/api_public_data.dart';
import 'package:webinar/common/data/app_data.dart';
import 'package:webinar/common/data/app_language.dart';
import 'package:webinar/common/enums/error_enum.dart';
import 'package:webinar/common/html_image_loading_widget.dart';
import 'package:webinar/common/utils/app_text.dart';
import 'package:webinar/common/utils/constants.dart';
import 'package:webinar/config/colors.dart';
import 'package:webinar/config/styles.dart';
import 'package:webinar/locator.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import 'package:webinar/app/widgets/main_widget/home_widget/single_course_widget/vimeo_video_player_widget.dart';

import '../../../../../../common/utils/date_formater.dart';
import '../../../../../../common/utils/utils.dart';
import '../../../../../../config/assets.dart';
import '../../../../../widgets/main_widget/home_widget/single_course_widget/course_video_player.dart';
import '../../../../../widgets/main_widget/home_widget/single_course_widget/single_course_widget.dart';
import '../../../../../widgets/main_widget/home_widget/single_course_widget/learning_widget.dart';

class SingleContentPage extends StatefulWidget {
  static const String pageName = '/single-content';

  const SingleContentPage({super.key});

  @override
  State<SingleContentPage> createState() => _SingleContentPageState();
}

class _SingleContentPageState extends State<SingleContentPage> {
  String tag = "_SingleContentPageState";

  List<String> videoFormats = [
    'mp4',
    'mkv',
    'mov',
    'wmv',
    'avi',
    'webm',
    'video'
  ];

  NoteModel? note;

  ContentItem? content;
  SingleContentModel? singleContentData;
  int? courseId;

  bool isLoading = true;
  bool isSpeakLoading = false;
  bool isPlayingText = false;

  final FlutterTts flutterTts = FlutterTts();
  final LessonTranslationService _lessonTranslation =
      LessonTranslationService();
  LessonSpeechLanguage _speechLanguage = LessonSpeechLanguage.english;
  List<String> _speechChunks = <String>[];
  int _speechChunkIndex = 0;
  int _resumeOffset = 0;
  int _chunkBaseOffset = 0;
  int _speechGeneration = 0;
  bool _speechPaused = false;

  String? previousContentLink;
  SingleContentModel? previousContentData;
  bool isDripContent = false;

  YoutubePlayerController? _playerController;

  List<ContentItem> contentList = [];
  late int contentListIndex;

  @override
  void initState() {
    super.initState();
    _configureNarration();

    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      content = (ModalRoute.of(context)!.settings.arguments as List)[0];
      courseId = (ModalRoute.of(context)!.settings.arguments as List)[1];
      try {
        previousContentLink =
            (ModalRoute.of(context)!.settings.arguments as List)[2];
      } catch (_) {}
      contentListIndex =
          (ModalRoute.of(context)!.settings.arguments as List)[3];
      try {
        final rawContentList = List<ContentItem>.from(
          (ModalRoute.of(context)!.settings.arguments as List)[4] as List,
        );
        // Keep the raw chapter sequence. Assignment cards are hidden from the
        // curriculum UI, but Next must still be able to open Assignment
        // Overview when an assignment follows the current lesson.
        contentList = rawContentList;

        // Resolve the current item again in case the caller supplied a stale
        // index.
        final currentId = content?.id;
        final resolvedIndex =
            contentList.indexWhere((item) => item.id == currentId);
        if (resolvedIndex >= 0) {
          contentListIndex = resolvedIndex;
        }
      } catch (_) {
        debugPrint("$tag error in getting list of all content data ========> ");
      }
      debugPrint("$tag course id ========> ${courseId.toString()}");
      debugPrint("$tag content ========> ${content?.toJson()}");
      debugPrint("$tag previousContentLink ========> $previousContentLink");

      Future.wait([getData(), getPreviousData(), getNote()]).then((value) {
        if (!mounted) return;
        if (previousContentData != null) {
          if (singleContentData?.checkPreviousParts == 1 &&
              (!(previousContentData?.authHasRead ?? true) ||
                  !(previousContentData?.passed ?? true) ||
                  (previousContentData?.assignmentStatus != 'passed'))) {
            isDripContent = true;
          }
        }

        if (singleContentData?.storage == 'youtube') {
          initYouTubePlayer();
        }
        setState(() {
          isLoading = false;
        });
      });
    });
  }

  void _configureNarration() {
    flutterTts.setCompletionHandler(() {
      if (!mounted || !isPlayingText || _speechPaused) return;
      final generation = _speechGeneration;
      _speechChunkIndex++;
      _resumeOffset = 0;
      if (_speechChunkIndex >= _speechChunks.length) {
        setState(() {
          isPlayingText = false;
          _speechPaused = false;
        });
        return;
      }
      Future<void>.delayed(Duration.zero, () => _speakChunk(generation));
    });
    flutterTts.setProgressHandler(
        (String text, int startOffset, int endOffset, String word) {
      if (!mounted || !isPlayingText || _speechPaused) return;
      if (_speechChunkIndex >= _speechChunks.length) return;
      final length = _speechChunks[_speechChunkIndex].length;
      _resumeOffset = (_chunkBaseOffset + endOffset).clamp(0, length).toInt();
    });
    flutterTts.setErrorHandler((message) {
      if (!mounted) return;
      setState(() {
        isPlayingText = false;
        isSpeakLoading = false;
        _speechPaused = false;
      });
      _speechMessage('The voice could not read this lesson: $message');
    });
    // flutter_tts expects a zero-argument VoidCallback here.
    // setErrorHandler accepts a message, but setCancelHandler does not.
    flutterTts.setCancelHandler(() {
      // Stopping narration intentionally must not restart it.
    });
  }

  void _speechMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  String _lessonPlainText() =>
      (parse(singleContentData?.content ?? '').body?.text ?? '').trim();

  Future<String> _resolveVoiceLocale(LessonSpeechLanguage language) async {
    final target = language.speechLocale.toLowerCase().replaceAll('_', '-');
    final languageCode = target.split('-').first;
    final dynamic available = await flutterTts.getLanguages;
    if (available is! List) {
      throw StateError('Unable to check installed text-to-speech voices.');
    }
    final supported = available.map((e) => e.toString()).toList();
    String normalized(String locale) =>
        locale.toLowerCase().replaceAll('_', '-');
    String? choice;
    for (final locale in supported) {
      if (normalized(locale) == target) {
        choice = locale;
        break;
      }
    }
    if (choice == null) {
      for (final locale in supported) {
        final code = normalized(locale);
        if (code == languageCode || code.startsWith('$languageCode-')) {
          choice = locale;
          break;
        }
      }
    }
    if (choice == null) {
      throw StateError(
          '${language.label} speech is not installed on this device. '
          'Install the corresponding voice in your phone’s Text-to-Speech settings.');
    }
    return choice;
  }

  Future<void> _stopNarration({bool reset = true}) async {
    _speechGeneration++;
    _speechPaused = false;
    if (mounted) {
      setState(() {
        isPlayingText = false;
        isSpeakLoading = false;
      });
    }
    await flutterTts.stop();
    if (reset) {
      _speechChunks = <String>[];
      _speechChunkIndex = 0;
      _resumeOffset = 0;
    }
  }

  Future<void> _pauseNarration() async {
    if (!isPlayingText) return;
    _speechGeneration++;
    _speechPaused = true;
    setState(() => isPlayingText = false);
    await flutterTts.stop();
  }

  Future<void> _startNarration() async {
    if (isSpeakLoading || isPlayingText) return;
    final lesson = _lessonPlainText();
    if (lesson.isEmpty) {
      _speechMessage('No text is available for this lesson.');
      return;
    }

    final generation = ++_speechGeneration;
    final continueFromPause = _speechPaused &&
        _speechChunks.isNotEmpty &&
        _speechChunkIndex < _speechChunks.length;
    setState(() {
      isSpeakLoading = true;
      _speechPaused = false;
    });
    try {
      final voice = await _resolveVoiceLocale(_speechLanguage);
      if (!mounted || generation != _speechGeneration) return;
      await flutterTts.setLanguage(voice);
      await flutterTts.setSpeechRate(0.48);
      if (Platform.isIOS) await flutterTts.setSharedInstance(true);

      if (!continueFromPause) {
        final translated =
            await _lessonTranslation.prepare(lesson, _speechLanguage);
        if (!mounted || generation != _speechGeneration) return;
        _speechChunks = splitAtWordBoundary(translated, 1800);
        _speechChunkIndex = 0;
        _resumeOffset = 0;
      }
      if (_speechChunks.isEmpty) {
        throw StateError('No readable text was generated.');
      }
      if (!mounted || generation != _speechGeneration) return;
      setState(() {
        isSpeakLoading = false;
        isPlayingText = true;
      });
      await _speakChunk(generation);
    } catch (error) {
      if (!mounted || generation != _speechGeneration) return;
      setState(() {
        isSpeakLoading = false;
        isPlayingText = false;
        _speechPaused = false;
      });
      _speechMessage(
          'Unable to start ${_speechLanguage.label} narration. $error');
    }
  }

  Future<void> _speakChunk(int generation) async {
    if (!mounted || generation != _speechGeneration || !isPlayingText) return;
    if (_speechChunkIndex >= _speechChunks.length) return;
    final full = _speechChunks[_speechChunkIndex];
    if (_resumeOffset >= full.length) {
      _speechChunkIndex++;
      _resumeOffset = 0;
      if (_speechChunkIndex >= _speechChunks.length) {
        if (mounted) setState(() => isPlayingText = false);
        return;
      }
      return _speakChunk(generation);
    }
    _chunkBaseOffset = _resumeOffset;
    try {
      final result = await flutterTts.speak(full.substring(_resumeOffset));
      if (result != 1 && mounted && generation == _speechGeneration) {
        throw StateError('The voice engine rejected the text.');
      }
    } catch (error) {
      if (!mounted || generation != _speechGeneration) return;
      setState(() {
        isPlayingText = false;
        _speechPaused = false;
      });
      _speechMessage('Unable to play lesson audio: $error');
    }
  }

  Future<void> _selectSpeechLanguage(LessonSpeechLanguage language) async {
    if (isSpeakLoading) return;
    // Do not silently substitute Hindi for regional languages which the
    // current translation service cannot actually produce.
    if (!language.supportsOnDeviceNarration) {
      _speechMessage(
        '${language.label} read aloud is not available yet. '
        'It requires a compatible translation and voice service.',
      );
      return;
    }
    await _stopNarration();
    if (!mounted) return;
    setState(() => _speechLanguage = language);
    // Selecting a language starts its narration automatically.
    await _startNarration();
  }

  // Unified lesson metadata and completion UI for YouTube, Vimeo, files,
  // videos and text lessons. Volume/publish date are intentionally hidden.
  static const Color _lessonBlue = Color(0xFF0D3CCF);
  static const Color _lessonInk = Color(0xFF172541);
  static const Color _lessonMuted = Color(0xFF72809A);

  bool get _isVideoLesson {
    if (content?.type != 'file') return false;
    final storage =
        (singleContentData?.storage ?? content?.storage ?? '').toLowerCase();
    final format =
        (singleContentData?.fileType ?? content?.fileType ?? '').toLowerCase();
    return storage == 'youtube' ||
        storage == 'vimeo' ||
        videoFormats.contains(format);
  }

  String get _lessonTypeLabel {
    if (_isVideoLesson) return 'Video lesson';
    if (content?.type == 'text_lesson') return 'Reading lesson';
    if (content?.type == 'session') return 'Live session';
    final format = (singleContentData?.fileType ?? content?.fileType ?? '')
        .trim()
        .toUpperCase();
    return format.isEmpty ? 'Course resource' : '$format resource';
  }

  IconData get _lessonTypeIcon {
    if (_isVideoLesson) return Icons.play_circle_outline_rounded;
    if (content?.type == 'text_lesson') return Icons.article_outlined;
    if (content?.type == 'session') return Icons.videocam_outlined;
    if ((singleContentData?.fileType ?? '').toLowerCase() == 'pdf') {
      return Icons.picture_as_pdf_outlined;
    }
    return Icons.insert_drive_file_outlined;
  }

  Widget _lessonHeading() {
    final chapterCount = contentList
        .where((element) =>
            element.type == 'file' ||
            element.type == 'text_lesson' ||
            element.type == 'session')
        .length;
    final chapterIndex = contentList
        .take(contentListIndex + 1)
        .where((element) =>
            element.type == 'file' ||
            element.type == 'text_lesson' ||
            element.type == 'session')
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          chapterCount > 0 && chapterIndex > 0
              ? 'LESSON $chapterIndex OF $chapterCount'
              : 'COURSE CONTENT',
          style: const TextStyle(
              color: _lessonBlue,
              letterSpacing: 1.2,
              fontSize: 11,
              fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        Text(singleContentData?.title ?? content?.title ?? '',
            style: const TextStyle(
                color: _lessonInk,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.30)),
      ],
    );
  }

  Widget _metadataItem(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
              color: const Color(0xFFE8EEFF),
              borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: _lessonBlue, size: 21),
        ),
        const SizedBox(width: 10),
        Expanded(
            child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(
                    color: _lessonMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500)),
            const SizedBox(height: 3),
            Text(value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: _lessonInk,
                    fontSize: 14,
                    fontWeight: FontWeight.w700)),
          ],
        )),
      ],
    );
  }

  Widget _lessonMetadataCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7ECF5)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x080D2F76), blurRadius: 18, offset: Offset(0, 5))
        ],
      ),
      child: Row(
        children: [
          Expanded(
              child: _metadataItem(_lessonTypeIcon, 'Type', _lessonTypeLabel)),
          const SizedBox(width: 12),
          Expanded(
              child: _metadataItem(
            content?.downloadable == 1
                ? Icons.file_download_outlined
                : Icons.lock_outline_rounded,
            'Downloadable',
            content?.downloadable == 1 ? 'Yes' : 'No',
          )),
        ],
      ),
    );
  }

  Widget _lessonCompletionCard() {
    final completed = content?.authHasRead == true;
    final chapterLessons = contentList
        .where((item) =>
            item.type == 'file' ||
            item.type == 'text_lesson' ||
            item.type == 'session')
        .toList();
    final total = chapterLessons.length;
    final done =
        chapterLessons.where((item) => item.authHasRead == true).length;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: completed ? const Color(0xFFF0FAF5) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color:
                completed ? const Color(0xFFC5E9D2) : const Color(0xFFE5EBF5)),
      ),
      child: Column(
        children: [
          Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: completed
                    ? const Color(0xFFDAF3E4)
                    : const Color(0xFFE8EEFF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                  completed
                      ? Icons.check_circle_rounded
                      : Icons.task_alt_rounded,
                  color: completed ? const Color(0xFF138456) : _lessonBlue),
            ),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    completed
                        ? 'Lesson completed'
                        : _isVideoLesson
                            ? 'Mark video as completed'
                            : 'I have read this lesson',
                    style: const TextStyle(
                        color: _lessonInk,
                        fontWeight: FontWeight.w700,
                        fontSize: 15)),
                const SizedBox(height: 3),
                Text(
                    _isVideoLesson
                        ? 'Automatically updates when video ends'
                        : 'Updates your learning progress',
                    style: const TextStyle(
                        color: _lessonMuted, fontSize: 11.5, height: 1.3)),
              ],
            )),
            if (_completionPending)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 11),
                child: SizedBox(
                    width: 19,
                    height: 19,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: _lessonBlue)),
              )
            else
              Switch.adaptive(
                value: completed,
                activeColor: const Color(0xFF138456),
                onChanged: _toggleLessonCompletion,
              ),
          ]),
          if (total > 0) ...[
            const SizedBox(height: 15),
            Row(children: [
              const Text('Chapter lesson progress',
                  style: TextStyle(color: _lessonMuted, fontSize: 12)),
              const Spacer(),
              Text('$done / $total completed',
                  style: const TextStyle(
                      color: _lessonInk,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 7),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: done / total,
                minHeight: 5,
                backgroundColor: const Color(0xFFE5EBF5),
                valueColor: const AlwaysStoppedAnimation<Color>(_lessonBlue),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _textLessonBody() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7ECF5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [
            Icon(Icons.menu_book_rounded, size: 18, color: _lessonBlue),
            SizedBox(width: 8),
            Text('LESSON MATERIAL',
                style: TextStyle(
                    color: _lessonBlue,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .7)),
          ]),
          const SizedBox(height: 13),
          HtmlWidget(
            singleContentData?.content ?? '',
            textStyle: const TextStyle(
                fontSize: 14.5, color: _lessonInk, height: 1.65),
            customStylesBuilder: (element) {
              if (element.localName == 'img') {
                return {
                  'display': 'block',
                  'width': '100%',
                  'max-width': '100%',
                  'height': 'auto',
                  'max-height': '320px',
                  'object-fit': 'contain',
                  'border-radius': '14px',
                  'margin': '10px 0',
                };
              }
              return null;
            },
            onErrorBuilder: (context, element, error) {
              debugPrint('Lesson HTML error: $error');
            },
          ),
        ],
      ),
    );
  }

  Widget _descriptionCard() {
    final description = (singleContentData?.description ?? '').trim();
    if (description.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7ECF5)),
      ),
      child: Text(description,
          style: const TextStyle(color: _lessonInk, fontSize: 14, height: 1.6)),
    );
  }

  Future<void> _markVideoFinished() async {
    // A video ending must never erase an existing manual completion.
    if (!mounted ||
        isDripContent ||
        _completionPending ||
        content?.authHasRead == true ||
        !_isVideoLesson) {
      return;
    }
    await _toggleLessonCompletion(true);
  }

  bool _completionPending = false;

  String? _learningItemKey(ContentItem item) {
    final type = (item.type ?? '').toLowerCase();
    if (type == 'text_lesson' || type == 'text') return 'text_lesson_id';
    if (type == 'session' || type == 'live_session') return 'session_id';

    // Video, PDF, audio and other uploaded learning materials are stored
    // as course files even when the UI presents a more specific label.
    if (type == 'file' ||
        type == 'video' ||
        type == 'pdf' ||
        type == 'audio' ||
        item.fileType != null) {
      return 'file_id';
    }
    return null;
  }

  Future<void> _toggleLessonCompletion(bool value) async {
    final item = content;
    final course = courseId;
    // The curriculum item id is the canonical database id used by the
    // learning-status endpoint. Fall back to the detail id only when needed.
    final id = item?.id ?? singleContentData?.id;
    final itemKey = item == null ? null : _learningItemKey(item);

    if (!mounted ||
        _completionPending ||
        item == null ||
        id == null ||
        itemKey == null ||
        course == null) {
      return;
    }

    final previous = item.authHasRead;
    setState(() {
      _completionPending = true;
      item.authHasRead = value;
    });

    bool success = false;
    try {
      success = await CourseService.toggle(
        course,
        itemKey,
        id.toString(),
        value,
      );
    } finally {
      if (success) {
        // Keep both the curriculum row and detail model synchronized so the
        // progress card updates immediately and stays correct on navigation.
        item.authHasRead = value;
        singleContentData?.authHasRead = value;
      } else {
        item.authHasRead = previous;
      }

      _completionPending = false;
      if (mounted) {
        setState(() {});
        if (!success) {
          final message = CourseService.lastToggleError;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
              (message == null || message.trim().isEmpty)
                  ? 'Could not save lesson progress. Please retry.'
                  : message,
            ),
            behavior: SnackBarBehavior.floating,
          ));
        }
      }
    }
  }

  Future getNote() async {
    final id = content?.id;
    if (id == null || !mounted) return;
    final result = await PersonalNoteService.getNote(id);
    if (!mounted || content?.id != id) return;
    note = result;
    setState(() {});
    debugPrint("$tag course id ========> ${courseId.toString()}");
    debugPrint("$tag content ========> ${content?.toJson()}");
  }

  Future getData() async {
    setState(() {
      isLoading = true;
    });
    singleContentData =
        await CourseService.getSingleContent(content?.link ?? '');
    if (!mounted) return;
    if (singleContentData?.authHasRead != null) {
      content?.authHasRead = singleContentData!.authHasRead;
    }
    //debugPrint("content link ==============> ${content?.link}");
    // debugPrint("singleContentData content ==============> ${singleContentData!.content}");

    /*if(singleContentData!.content!.contains("img")) {
      debugPrint("singleContentData content ==============> have image");
    } else {
      debugPrint("singleContentData content ==============> do not have image");
    }*/

    if (content?.type == 'text_lesson') {
      // flutterTts.setInitHandler(() {});
      if (Platform.isIOS) {
        flutterTts.setSharedInstance(true);
      }
    }
  }

  Future getPreviousData() async {
    if (previousContentLink == null) {
      return;
    }

    previousContentData =
        await CourseService.getSingleContent(previousContentLink!);
  }

  String? get _durationKey => content?.type == 'file'
      ? VideoDuration.regularKey(content?.id, content?.createdAt)
      : null;

  ValueChanged<int> _durationCallback() {
    final key = _durationKey;
    return (seconds) => VideoDuration.remember(key, seconds);
  }

  void initYouTubePlayer() {
    _playerController?.dispose();
    final videoId =
        YoutubePlayer.convertUrlToId(singleContentData?.file ?? '') ?? '';
    if (videoId.isEmpty) {
      _playerController = null;
      return;
    }
    _playerController = YoutubePlayerController(
      initialVideoId: videoId,
      flags: const YoutubePlayerFlags(
        mute: false,
        autoPlay: true,
        disableDragSeek: false,
        loop: false,
        isLive: false,
        forceHD: false,
        enableCaption: true,
      ),
    );
    final controller = _playerController!;
    final report = _durationCallback();
    controller.addListener(() {
      if (!mounted || _playerController != controller) return;
      final seconds = controller.metadata.duration.inSeconds;
      if (seconds > 0) report(seconds);
    });
  }

  @override
  Widget build(BuildContext context) {
    // print(content?.type);
    // print(content?.storage ?? '');
    // print(content?.downloadable == 1 || ( content?.type == 'file' && ([ 'upload_archive', 'external_link', 'google_drive', 'iframe', 'secure_host', 'upload' ].contains(content?.storage ?? '')) ));
    return directionality(
      child: youTubePlayerWidget(),
    );
  }

  ContentItem? get _nextAssignmentItem {
    final nextIndex = contentListIndex + 1;
    if (nextIndex >= 0 && nextIndex < contentList.length) {
      final nextItem = contentList[nextIndex];
      if (nextItem.type == 'assignment') {
        return nextItem;
      }
    }
    return null;
  }

  Widget pageButton({bool showViewButton = true}) {
    final nextAssignment = _nextAssignmentItem;

    return AnimatedPositioned(
        duration: const Duration(milliseconds: 500),
        bottom: 0,
        child: Container(
          width: getSize().width,
          padding:
              const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 20),
          decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                boxShadow(Colors.black.withValues(alpha: .1), blur: 15, y: -3)
              ],
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(30))),
          child: nextAssignment != null
              ? button(
                  onTap: () async {
                    await _stopNarration();
                    await LearningWidget.openAssignment(nextAssignment.id);
                  },
                  width: getSize().width,
                  height: 52,
                  text: 'View Assignments',
                  bgColor: green77(),
                  textColor: Colors.white,
                  raduis: 15,
                )
              : content?.type == 'file'
                  ? Row(
                      children: [
                        // download
                        if (content?.downloadable == 1) ...{
                          Expanded(
                            child: button(
                                onTap: () {
                                  downloadSheet(
                                      '${Constants.baseUrl}files/${content?.id}/download',
                                      singleContentData?.file
                                              ?.split('/')
                                              .last ??
                                          '${singleContentData?.title}.${singleContentData?.fileType}');
                                },
                                width: getSize().width,
                                height: 52,
                                text: appText.download,
                                bgColor: green77(),
                                textColor: Colors.white),
                          ),
                          if (showViewButton) ...{
                            space(0, width: 16),
                          }
                        },

                        // view
                        if (showViewButton) ...{
                          Expanded(
                            child: button(
                                onTap: () {
                                  // print(singleContentData?.storage);
                                  // print(singleContentData?.fileType);
                                  // print(singleContentData?.downloadLink);

                                  if (singleContentData?.fileType == 'pdf') {
                                    nextRoute(PdfViewerPage.pageName,
                                        arguments: [
                                          singleContentData?.file,
                                          singleContentData?.title,
                                        ]);
                                    return;
                                  }

                                  // String url = '${Constants.baseUrl}panel/files/${singleContentData?.id}';
                                  // print('${Constants.baseUrl}panel/files/${singleContentData?.id}');

                                  switch (singleContentData?.storage ?? '') {
                                    case 'upload':
                                    case 'upload_archive':
                                    case 'external_link':
                                    case 'google_drive':
                                    case 'iframe':
                                    case 'secure_host':
                                      nextRoute(WebViewPage.pageName,
                                          arguments: [
                                            singleContentData?.file,
                                            singleContentData?.title,
                                            true,
                                            LoadRequestMethod.get
                                          ]);
                                      return;

                                    case 's3':
                                      {
                                        if (singleContentData?.fileType !=
                                            'video') {
                                          nextRoute(WebViewPage.pageName,
                                              arguments: [
                                                singleContentData?.file,
                                                singleContentData?.title,
                                                singleContentData?.fileType ==
                                                        'pdf'
                                                    ? false
                                                    : true, // if pdf file. Authorization token not be sent
                                                LoadRequestMethod.get
                                              ]);
                                          return;
                                        }
                                      }

                                    default:
                                  }

                                  showSnackBar(ErrorEnum.alert,
                                      appText.noContentForShow);
                                },
                                width: getSize().width,
                                height: 52,
                                text: buttonText(
                                    singleContentData?.storage ?? '',
                                    singleContentData?.fileType ?? ''),
                                bgColor: green77(),
                                textColor: Colors.white),
                          ),
                        }
                      ],
                    )
                  : content?.type == 'text_lesson'
                      ? Row(
                          children: [
                            Expanded(
                              child: button(
                                onTap: () async {
                                  await _stopNarration();
                                  if (mounted) backRoute();
                                },
                                width: getSize().width,
                                height: 52,
                                text: appText.back,
                                bgColor: green77(),
                                textColor: Colors.white,
                              ),
                            ),
                            space(0, width: 8),
                            PopupMenuButton<LessonSpeechLanguage>(
                              enabled: !isSpeakLoading,
                              constraints: const BoxConstraints(
                                  minWidth: 220, maxWidth: 290),
                              onSelected: _selectSpeechLanguage,
                              itemBuilder: (context) => LessonSpeechLanguage
                                  .values
                                  .map((language) => PopupMenuItem(
                                        value: language,
                                        child: Row(
                                          children: [
                                            if (language == _speechLanguage)
                                              Icon(Icons.check_rounded,
                                                  color: green77(), size: 19)
                                            else
                                              const SizedBox(width: 19),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    language.label,
                                                    style: TextStyle(
                                                      color: language
                                                              .supportsOnDeviceNarration
                                                          ? null
                                                          : Colors.grey,
                                                    ),
                                                  ),
                                                  if (!language
                                                      .supportsOnDeviceNarration)
                                                    const Text(
                                                      'Requires additional support',
                                                      style: TextStyle(
                                                        color: Colors.grey,
                                                        fontSize: 11,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ))
                                  .toList(),
                              child: Semantics(
                                button: true,
                                label: 'Choose read aloud language',
                                child: Container(
                                  width: 132,
                                  height: 52,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: green77()),
                                    borderRadius: borderRadius(),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.language_rounded,
                                          size: 19, color: green77()),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          _speechLanguage.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              color: green77(),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                      Icon(Icons.arrow_drop_down,
                                          color: green77(), size: 17),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            space(0, width: 8),
                            Semantics(
                              button: true,
                              label: isPlayingText
                                  ? 'Pause narration'
                                  : (_speechPaused
                                      ? 'Resume narration'
                                      : 'Start narration'),
                              child: GestureDetector(
                                onTap: isSpeakLoading
                                    ? null
                                    : () async {
                                        if (isPlayingText) {
                                          await _pauseNarration();
                                        } else {
                                          await _startNarration();
                                        }
                                      },
                                child: Container(
                                  width: 55,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: green77(),
                                    borderRadius: borderRadius(),
                                  ),
                                  child: isSpeakLoading
                                      ? loading(color: Colors.white)
                                      : Icon(
                                          isPlayingText
                                              ? Icons.pause_rounded
                                              : Icons.play_arrow_rounded,
                                          color: Colors.white,
                                        ),
                                ),
                              ),
                            ),
                          ],
                        )
                      : Row(
                          // session
                          children: [
                            // join
                            Expanded(
                                child: button(
                                    onTap: () async {
                                      if (!(singleContentData?.isFinished ??
                                          false)) {
                                        if (singleContentData?.sessionApi ==
                                            'agora') {
                                          nextRoute(WebViewPage.pageName,
                                              arguments: [
                                                '${Constants.baseUrl}panel/webinars/session/agora/${singleContentData?.id ?? ''}',
                                                singleContentData?.title ?? '',
                                                true,
                                                LoadRequestMethod.get
                                              ]);
                                        } else {
                                          String token =
                                              await AppData.getAccessToken();

                                          Map<String, String> headers = {
                                            "Authorization": "Bearer $token",
                                            "Content-Type": "application/json",
                                            'Accept': 'application/json',
                                            'x-api-key': Constants.apiKey,
                                            'x-locale': locator<AppLanguage>()
                                                .currentLanguage
                                                .toLowerCase(),
                                          };

                                          safeLaunchUrlString(
                                              singleContentData?.link ?? '',
                                              webViewConfiguration:
                                                  WebViewConfiguration(
                                                headers: headers,
                                              ),
                                              mode: LaunchMode
                                                  .externalApplication);
                                        }
                                      }
                                    },
                                    width: getSize().width,
                                    height: 52,
                                    text: appText.join,
                                    bgColor:
                                        (singleContentData?.isFinished ?? false)
                                            ? greyCF.withValues(alpha: .8)
                                            : green77(),
                                    textColor: Colors.white)),

                            space(0, width: 16),

                            // join
                            Expanded(
                                child: button(
                              onTap: () {
                                try {
                                  if (!(singleContentData?.isFinished ??
                                      false)) {
                                    DateTime start = DateTime(
                                      DateTime.fromMillisecondsSinceEpoch(
                                              (singleContentData?.date ?? 0) *
                                                  1000,
                                              isUtc: true)
                                          .year,
                                      DateTime.fromMillisecondsSinceEpoch(
                                              (singleContentData?.date ?? 0) *
                                                  1000,
                                              isUtc: true)
                                          .month,
                                      DateTime.fromMillisecondsSinceEpoch(
                                              (singleContentData?.date ?? 0) *
                                                  1000,
                                              isUtc: true)
                                          .day,
                                      DateTime.fromMillisecondsSinceEpoch(
                                              (singleContentData?.date ?? 0) *
                                                  1000,
                                              isUtc: true)
                                          .hour,
                                      DateTime.fromMillisecondsSinceEpoch(
                                              (singleContentData?.date ?? 0) *
                                                  1000,
                                              isUtc: true)
                                          .minute,
                                    );
                                    DateTime end = DateTime(
                                      DateTime.fromMillisecondsSinceEpoch(
                                              (singleContentData?.date ?? 0) *
                                                  1000,
                                              isUtc: true)
                                          .year,
                                      DateTime.fromMillisecondsSinceEpoch(
                                              (singleContentData?.date ?? 0) *
                                                  1000,
                                              isUtc: true)
                                          .month,
                                      DateTime.fromMillisecondsSinceEpoch(
                                              (singleContentData?.date ?? 0) *
                                                  1000,
                                              isUtc: true)
                                          .day,
                                      DateTime.fromMillisecondsSinceEpoch(
                                              (singleContentData?.date ?? 0) *
                                                  1000,
                                              isUtc: true)
                                          .hour,
                                      (DateTime.fromMillisecondsSinceEpoch(
                                                  (singleContentData?.date ??
                                                          0) *
                                                      1000,
                                                  isUtc: true)
                                              .minute +
                                          (singleContentData?.duration ?? 0)),
                                    );

                                    final Event event = Event(
                                      title: singleContentData?.title ?? '',
                                      description: appText.webinar,
                                      startDate: start,
                                      endDate: end,
                                      iosParams: const IOSParams(),
                                      androidParams: const AndroidParams(),
                                    );

                                    Add2Calendar.addEvent2Cal(event);
                                  }
                                } catch (_) {}
                              },
                              width: getSize().width,
                              height: 52,
                              text: appText.addToCalendar,
                              bgColor: Colors.white,
                              textColor:
                                  (singleContentData?.isFinished ?? false)
                                      ? greyCF
                                      : green77(),
                              borderColor:
                                  (singleContentData?.isFinished ?? false)
                                      ? greyCF.withValues(alpha: .8)
                                      : green77(),
                            )),
                          ],
                        ),
        ));
  }

  String buttonText(String storage, String fileType) {
    switch (storage) {
      case 'upload_archive':
        return appText.view;

      case 'upload':
        return appText.view;

      default:
        return appText.view;
    }
  }

  Widget youTubePlayerWidget() {
    if (isLoading) {
      return Container(
        decoration: BoxDecoration(
          color: greyFA,
        ),
        child: Center(child: loading()),
      );
    } else if (singleContentData?.storage == 'youtube') {
      if (_playerController == null) {
        return Container(
          decoration: BoxDecoration(
            color: greyFA,
          ),
          child: Center(child: loading()),
        );
      } else {
        return YoutubePlayerBuilder(
          player: YoutubePlayer(
            controller: _playerController!,
            onEnded: (_) => _markVideoFinished(),
            showVideoProgressIndicator: true,
            progressIndicatorColor: Colors.blueAccent,
          ),
          builder: (context, player) {
            return Scaffold(
              backgroundColor: const Color(0xFFF6F8FC),
              appBar: appbar(
                title: appText.courseDetails,
                rightIcon: AppAssets.shareSvg,
                onTapRightIcon: () {
                  debugPrint(
                      "$tag Single course id ========> ${courseId.toString()}");
                  debugPrint(
                      "$tag Single content ========> ${content?.toJson()}");
                  debugPrint(
                      "$tag Single Content Data =============> ${singleContentData!.toJson()}");

                  String link =
                      "https://profitfromit.co.in/course/$courseId/lesson/${singleContentData!.id}";
                  if (Platform.isIOS) {
                    shareBlog(
                      context,
                      singleContentData!.title ?? '',
                      link,
                    );
                  } else {
                    String shareMsg = "${singleContentData!.title}\n\n$link";
                    Share.share(shareMsg ?? '');
                  }
                },
              ),
              body: isLoading
                  ? loading()
                  : Stack(
                      children: [
                        // details
                        Positioned.fill(
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: padding(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                space(20),
                                _lessonHeading(),

                                if (isDripContent) ...{
                                  space(20),
                                  Container(
                                    width: getSize().width,
                                    padding:
                                        padding(vertical: 20, horizontal: 10),
                                    decoration: BoxDecoration(
                                        borderRadius: borderRadius(),
                                        border: Border.all(color: greyE7)),
                                    child: Column(
                                      children: [
                                        SvgPicture.asset(
                                            AppAssets.accessDeniedSvg),
                                        Text(
                                          appText.accessDenied,
                                          style: style16Bold()
                                              .copyWith(color: grey33),
                                        ),
                                        space(8),
                                        Text(
                                          appText.accessDeniedDesc,
                                          style: style14Regular()
                                              .copyWith(color: greyA5),
                                          textAlign: TextAlign.center,
                                        ),
                                      ],
                                    ),
                                  )
                                } else ...{
                                  if ((singleContentData?.storage == 'upload' ||
                                          singleContentData?.storage ==
                                              'external_link' ||
                                          singleContentData?.storage == 's3') &&
                                      videoFormats.contains(singleContentData
                                          ?.fileType
                                          ?.toLowerCase())) ...{
                                    space(20),
                                    CourseVideoPlayer(
                                      singleContentData?.file ?? '',
                                      '',
                                      Constants.contentRouteObserver,
                                      key: ValueKey(
                                          'native:${singleContentData?.id}'),
                                      onCompleted: _markVideoFinished,
                                      onDuration: _durationCallback(),
                                    ),
                                  },
                                  if (singleContentData?.storage == 'vimeo' ||
                                      singleContentData?.storage ==
                                          'youtube') ...{
                                    player

                                    // youTubePlayerWidget()

                                    // PodVideoPlayerDev(
                                    //   singleContentData?.file ?? '',
                                    //   singleContentData?.storage ?? '',
                                    //   Constants.contentRouteObserver
                                    // )
                                  },
                                },

                                space(20),

                                // Only the two requested attributes are displayed.

                                _lessonMetadataCard(),

                                if (content?.type == 'text_lesson') ...{
                                  space(20),
                                  _textLessonBody(),
                                } else ...{
                                  space(20),
                                  _descriptionCard(),
                                },

                                space(20),

                                if (!isDripContent) ...{
                                  // Completion updates the server-backed course progress.

                                  _lessonCompletionCard(),

                                  space(20),
                                },

                                if (PublicData.apiConfigData?[
                                        'course_notes_status'] ==
                                    '1') ...{
                                  // add note
                                  Row(
                                    children: [
                                      // add a note
                                      Expanded(
                                          child: button(
                                              onTap: () async {
                                                if (!mounted ||
                                                    courseId == null ||
                                                    singleContentData?.id ==
                                                        null) {
                                                  return;
                                                }
                                                if (note == null) {
                                                  bool? res =
                                                      await SingleCourseWidget
                                                          .showAddNoteDialog(
                                                              courseId!,
                                                              singleContentData!
                                                                  .id!,
                                                              text: note?.note);

                                                  if (res ?? false) {
                                                    getNote();
                                                  }
                                                } else {
                                                  SingleCourseWidget
                                                      .viewNoteDialog(
                                                    courseId!,
                                                    singleContentData!.id!,
                                                    note?.note ?? '',
                                                    () async {
                                                      // onTapEdit
                                                      if (!mounted ||
                                                          courseId == null ||
                                                          singleContentData
                                                                  ?.id ==
                                                              null) {
                                                        return;
                                                      }
                                                      backRoute();

                                                      bool? res =
                                                          await SingleCourseWidget
                                                              .showAddNoteDialog(
                                                                  courseId!,
                                                                  singleContentData!
                                                                      .id!,
                                                                  text: note
                                                                      ?.note);

                                                      if (res ?? false) {
                                                        getNote();
                                                      }
                                                    },
                                                    () {
                                                      // onTapAttachment
                                                      backRoute();

                                                      SingleCourseWidget
                                                          .showNoteAttachmentDialog(
                                                              () {
                                                        // onTapRemove
                                                      }, () {
                                                        // onTapDownload
                                                        final attachment =
                                                            note?.attachment;
                                                        if (attachment !=
                                                                null &&
                                                            attachment
                                                                .isNotEmpty) {
                                                          downloadSheet(
                                                              attachment,
                                                              attachment
                                                                  .split('/')
                                                                  .last);
                                                        }
                                                      },
                                                              note?.attachment !=
                                                                  null // hasFileForDownload
                                                              );
                                                    },
                                                    note?.attachment != null,
                                                  );
                                                }
                                              },
                                              width: getSize().width,
                                              height: 52,
                                              text: note == null
                                                  ? appText.addANote
                                                  : appText.viewNote,
                                              bgColor: Colors.white,
                                              textColor: green77(),
                                              borderColor: green77(),
                                              raduis: 15)),

                                      if (note != null) ...{
                                        space(0, width: 16),
                                        button(
                                            onTap: () {
                                              PersonalNoteService.delete(
                                                  note!.id!);
                                              note = null;
                                              setState(() {});
                                            },
                                            width: 52,
                                            height: 52,
                                            text: '',
                                            bgColor: Colors.transparent,
                                            textColor: Colors.white,
                                            borderColor: red49,
                                            iconPath: AppAssets.delete2Svg,
                                            iconColor: red49,
                                            raduis: 20)
                                      }
                                    ],
                                  ),
                                },

                                // attachments
                                if (singleContentData
                                        ?.attachments?.isNotEmpty ??
                                    false) ...{
                                  SizedBox(
                                    width: getSize().width,
                                    child: SingleChildScrollView(
                                      physics: const BouncingScrollPhysics(),
                                      child: Row(
                                        children: [
                                          ...List.generate(
                                              singleContentData
                                                      ?.attachments?.length ??
                                                  0, (index) {
                                            return horizontalChapterItem(
                                              green50,
                                              AppAssets.paperDownloadSvg,
                                              singleContentData
                                                      ?.attachments?[index]
                                                      .title ??
                                                  '',
                                              singleContentData
                                                      ?.attachments?[index]
                                                      .volume ??
                                                  '',
                                              () {
                                                downloadSheet(
                                                    '${Constants.baseUrl}files/${content?.id}/download',
                                                    singleContentData
                                                            ?.attachments?[
                                                                index]
                                                            .file
                                                            ?.split('/')
                                                            .last ??
                                                        '');
                                              },
                                            );
                                          })
                                        ],
                                      ),
                                    ),
                                  )
                                },

                                if (contentListIndex <
                                    contentList.length - 1) ...{
                                  button(
                                    onTap: () {
                                      checkNextVideo();
                                    },
                                    width: getSize().width,
                                    height: 52,
                                    text: _nextAssignmentItem != null
                                        ? 'View Assignments'
                                        : appText.next,
                                    bgColor: green77(),
                                    textColor: Colors.white,
                                    raduis: 15,
                                  ),
                                  space(20),
                                },

                                space(200),
                              ],
                            ),
                          ),
                        ),

                        // button
                        if (!isDripContent) ...{
                          if (content?.fileType == 'pdf') ...{
                            pageButton(),
                          } else if (content?.downloadable == 1 ||
                              (content?.type == 'file' &&
                                  ([
                                    'upload_archive',
                                    'external_link',
                                    'google_drive',
                                    'iframe',
                                    'secure_host',
                                  ].contains(content?.storage ?? '')))) ...{
                            pageButton(
                                showViewButton: ([
                              'upload_archive',
                              'external_link',
                              'google_drive',
                              'iframe',
                              'secure_host',
                            ].contains(content?.storage ?? '')))
                          } else if (content?.type != 'file') ...{
                            pageButton(),
                          }
                        }
                      ],
                    ),
            );
          },
        );
      }
    } else {
      return Scaffold(
        backgroundColor: const Color(0xFFF6F8FC),
        appBar: appbar(
          title: appText.courseDetails,
          rightIcon: AppAssets.shareSvg,
          onTapRightIcon: () {
            debugPrint(
                "$tag Single course id ========> ${courseId.toString()}");
            debugPrint("$tag Single content ========> ${content?.toJson()}");
            debugPrint(
                "$tag Single Content Data =============> ${singleContentData!.toJson()}");

            String link =
                "https://profitfromit.co.in/course/$courseId/lesson/${singleContentData!.id}";

            if (Platform.isIOS) {
              shareBlog(
                context,
                singleContentData!.title ?? '',
                link,
              );
            } else {
              String shareMsg = "${singleContentData!.title}\n\n$link";
              Share.share(shareMsg ?? '');
            }
          },
        ),
        body: isLoading
            ? loading()
            : Stack(
                children: [
                  // details
                  Positioned.fill(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: padding(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          space(20),
                          _lessonHeading(),

                          if (isDripContent) ...{
                            space(20),
                            Container(
                              width: getSize().width,
                              padding: padding(vertical: 20, horizontal: 10),
                              decoration: BoxDecoration(
                                  borderRadius: borderRadius(),
                                  border: Border.all(color: greyE7)),
                              child: Column(
                                children: [
                                  SvgPicture.asset(AppAssets.accessDeniedSvg),
                                  Text(
                                    appText.accessDenied,
                                    style:
                                        style16Bold().copyWith(color: grey33),
                                  ),
                                  space(8),
                                  Text(
                                    appText.accessDeniedDesc,
                                    style: style14Regular()
                                        .copyWith(color: greyA5),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            )
                          } else ...{
                            if ((singleContentData?.storage == 'upload' ||
                                    singleContentData?.storage ==
                                        'external_link' ||
                                    singleContentData?.storage == 's3') &&
                                videoFormats.contains(singleContentData
                                    ?.fileType
                                    ?.toLowerCase())) ...{
                              space(20),
                              CourseVideoPlayer(singleContentData?.file ?? '',
                                  '', Constants.contentRouteObserver,
                                  key: ValueKey(
                                      'native:${singleContentData?.id}'),
                                  onCompleted: _markVideoFinished,
                                  onDuration: _durationCallback()),
                            },
                            if (singleContentData?.storage == 'vimeo') ...{
                              VimeoVideoPlayerWidget(
                                singleContentData?.file ?? '',
                                key: ValueKey(
                                    'vimeo:$courseId:${content?.id}:${singleContentData?.file}'),
                                resumeKey: 'course:$courseId:${content?.id}',
                                onCompleted: _markVideoFinished,
                                onDuration: _durationCallback(),
                              ),
                            },
                          },

                          space(20),
                          // Only the two requested attributes are displayed.

                          _lessonMetadataCard(),

                          if (content?.type == 'text_lesson') ...{
                            space(20),
                            _textLessonBody(),
                          } else ...{
                            space(20),
                            _descriptionCard(),
                          },

                          space(20),

                          if (!isDripContent) ...{
                            // Completion updates the server-backed course progress.

                            _lessonCompletionCard(),

                            space(20),
                          },

                          if (PublicData
                                  .apiConfigData?['course_notes_status'] ==
                              '1') ...{
                            // add note
                            Row(
                              children: [
                                // add a note
                                Expanded(
                                    child: button(
                                        onTap: () async {
                                          if (!mounted ||
                                              courseId == null ||
                                              singleContentData?.id == null) {
                                            return;
                                          }
                                          if (note == null) {
                                            bool? res = await SingleCourseWidget
                                                .showAddNoteDialog(courseId!,
                                                    singleContentData!.id!,
                                                    text: note?.note);

                                            if (res ?? false) {
                                              getNote();
                                            }
                                          } else {
                                            SingleCourseWidget.viewNoteDialog(
                                              courseId!,
                                              singleContentData!.id!,
                                              note?.note ?? '',
                                              () async {
                                                // onTapEdit
                                                if (!mounted ||
                                                    courseId == null ||
                                                    singleContentData?.id ==
                                                        null) {
                                                  return;
                                                }
                                                backRoute();

                                                bool? res =
                                                    await SingleCourseWidget
                                                        .showAddNoteDialog(
                                                            courseId!,
                                                            singleContentData!
                                                                .id!,
                                                            text: note?.note);

                                                if (res ?? false) {
                                                  getNote();
                                                }
                                              },
                                              () {
                                                // onTapAttachment
                                                backRoute();

                                                SingleCourseWidget
                                                    .showNoteAttachmentDialog(
                                                        () {
                                                  // onTapRemove
                                                }, () {
                                                  // onTapDownload
                                                  final attachment =
                                                      note?.attachment;
                                                  if (attachment != null &&
                                                      attachment.isNotEmpty) {
                                                    downloadSheet(
                                                        attachment,
                                                        attachment
                                                            .split('/')
                                                            .last);
                                                  }
                                                },
                                                        note?.attachment !=
                                                            null // hasFileForDownload
                                                        );
                                              },
                                              note?.attachment != null,
                                            );
                                          }
                                        },
                                        width: getSize().width,
                                        height: 52,
                                        text: note == null
                                            ? appText.addANote
                                            : appText.viewNote,
                                        bgColor: Colors.white,
                                        textColor: green77(),
                                        borderColor: green77(),
                                        raduis: 15)),

                                if (note != null) ...{
                                  space(0, width: 16),
                                  button(
                                      onTap: () {
                                        PersonalNoteService.delete(note!.id!);
                                        note = null;
                                        setState(() {});
                                      },
                                      width: 52,
                                      height: 52,
                                      text: '',
                                      bgColor: Colors.transparent,
                                      textColor: Colors.white,
                                      borderColor: red49,
                                      iconPath: AppAssets.delete2Svg,
                                      iconColor: red49,
                                      raduis: 20)
                                }
                              ],
                            ),
                          },

                          // attachments
                          if (singleContentData?.attachments?.isNotEmpty ??
                              false) ...{
                            SizedBox(
                              width: getSize().width,
                              child: SingleChildScrollView(
                                physics: const BouncingScrollPhysics(),
                                child: Row(
                                  children: [
                                    ...List.generate(
                                        singleContentData
                                                ?.attachments?.length ??
                                            0, (index) {
                                      return horizontalChapterItem(
                                        green50,
                                        AppAssets.paperDownloadSvg,
                                        singleContentData
                                                ?.attachments?[index].title ??
                                            '',
                                        singleContentData
                                                ?.attachments?[index].volume ??
                                            '',
                                        () {
                                          downloadSheet(
                                              '${Constants.baseUrl}files/${content?.id}/download',
                                              singleContentData
                                                      ?.attachments?[index].file
                                                      ?.split('/')
                                                      .last ??
                                                  '');
                                        },
                                      );
                                    })
                                  ],
                                ),
                              ),
                            )
                          },

                          if (contentListIndex < contentList.length - 1) ...{
                            button(
                              onTap: () {
                                checkNextVideo();
                              },
                              width: getSize().width,
                              height: 52,
                              text: _nextAssignmentItem != null
                                  ? 'View Assignments'
                                  : appText.next,
                              bgColor: green77(),
                              textColor: Colors.white,
                              raduis: 15,
                            ),
                            space(20),
                          },

                          space(200),
                        ],
                      ),
                    ),
                  ),

                  // button
                  if (!isDripContent) ...{
                    if (content?.fileType == 'pdf') ...{
                      pageButton(),
                    } else if (content?.downloadable == 1 ||
                        (content?.type == 'file' &&
                            ([
                              'upload_archive',
                              'external_link',
                              'google_drive',
                              'iframe',
                              'secure_host',
                            ].contains(content?.storage ?? '')))) ...{
                      pageButton(
                          showViewButton: ([
                        'upload_archive',
                        'external_link',
                        'google_drive',
                        'iframe',
                        'secure_host',
                      ].contains(content?.storage ?? '')))
                    } else if (content?.type != 'file') ...{
                      pageButton(),
                    }
                  }
                ],
              ),
      );
    }
  }

  @override
  void dispose() {
    _speechGeneration++;
    flutterTts.stop();
    _playerController?.dispose();
    super.dispose();
  }

  @override
  void deactivate() {
    if (_playerController != null) {
      _playerController!.pause();
    }
    super.deactivate();
  }

  Future<void> checkNextVideo() async {
    final nextIndex = contentListIndex + 1;

    if (nextIndex >= contentList.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No more items')),
      );
      return;
    }

    final nextItem = contentList[nextIndex];

    // Assignment is a valid next step in the course sequence.
    // It also remains visible in Course Details/Learning.
    if (nextItem.type == 'assignment') {
      await _stopNarration();
      await LearningWidget.openAssignment(nextItem.id);
      return;
    }

    // Clear narration before loading a different lesson.
    await _stopNarration();
    setState(() {
      previousContentLink = contentList[contentListIndex].link;
      contentListIndex = nextIndex;
      content = nextItem;
      // courseId is the parent course id. Never replace it with a lesson id.
      isLoading = true;
      isDripContent = false;
    });

    Future.wait([getData(), getPreviousData(), getNote()]).then((value) {
      if (!mounted) return;

      if (previousContentData != null) {
        if (singleContentData?.checkPreviousParts == 1 &&
            (!(previousContentData?.authHasRead ?? true) ||
                !(previousContentData?.passed ?? true) ||
                (previousContentData?.assignmentStatus != 'passed'))) {
          isDripContent = true;
        }
      }

      if (singleContentData?.storage == 'youtube') {
        initYouTubePlayer();
      } else {
        _playerController?.dispose();
        _playerController = null;
      }
      setState(() {
        isLoading = false;
      });
    });
  }
}
