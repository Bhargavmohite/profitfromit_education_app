import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:file_picker/file_picker.dart';
import 'package:webinar/app/widgets/main_widget/assignment_widget/assignment_attachment_actions.dart';
import 'package:webinar/app/services/user_service/assignment_service.dart';
import 'package:webinar/common/common.dart';
import 'package:webinar/common/components.dart';
import 'package:webinar/common/utils/app_text.dart';
import 'package:webinar/common/utils/date_formater.dart';
import 'package:webinar/config/assets.dart';
import 'package:webinar/config/colors.dart';
import 'package:webinar/config/styles.dart';
import '../../../models/chat_model.dart';

class AssignmentHistoryWidget {
  static Widget message(ChatModel data) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      width: getSize().width,
      child: Column(
        crossAxisAlignment: data.sender == null
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          // icon and title
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (data.sender != null) ...{
                Container(
                  margin: const EdgeInsetsDirectional.only(end: 12),
                  decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                    boxShadow(Colors.black.withValues(alpha: .11),
                        blur: 15, y: 10)
                  ]),
                  child: ClipRRect(
                      borderRadius: borderRadius(radius: 48),
                      child: fadeInImage(data.sender?.avatar ?? '', 48, 48)),
                ),
              },

              // message
              Expanded(
                  child: Container(
                width: getSize().width,
                alignment: data.sender == null
                    ? AlignmentDirectional.centerEnd
                    : AlignmentDirectional.centerStart,
                child: Container(
                  padding: padding(horizontal: 16, vertical: 16),
                  decoration: BoxDecoration(
                      color: data.sender == null ? green77() : greyE7,
                      borderRadius: BorderRadiusDirectional.only(
                          topEnd: const Radius.circular(20),
                          topStart: const Radius.circular(20),
                          bottomEnd:
                              Radius.circular(data.sender == null ? 0 : 20),
                          bottomStart:
                              Radius.circular(data.sender == null ? 20 : 0))),
                  child: Text(
                    data.message ?? '',
                    style: style14Regular().copyWith(
                        color: data.sender != null ? greyA5 : Colors.white),
                  ),
                ),
              ))
            ],
          ),

          // date
          Padding(
            padding: EdgeInsetsDirectional.only(
                start: data.sender == null ? 0 : 60, top: 8),
            child: Text(
              timeStampToDate((data.createdAt ?? 0) * 1000),
              style: style12Regular().copyWith(color: greyA5),
            ),
          ),

          // file
          if (data.filePath != null) ...{
            Container(
              margin: EdgeInsetsDirectional.only(
                  top: 12, start: data.sender == null ? 0 : 60),
              width: getSize().width,
              alignment: data.sender == null
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              child: GestureDetector(
                onTap: () {
                  AssignmentAttachmentActions.open(
                      navigatorKey.currentContext!,
                      data.filePath!,
                      data.fileTitle ?? data.filePath!.split('/').last);
                },
                child: Container(
                  padding: padding(horizontal: 14, vertical: 12),
                  constraints: BoxConstraints(
                      minWidth: getSize().width * .1,
                      maxWidth: getSize().width * .7),
                  decoration: BoxDecoration(
                      color: greyF8,
                      borderRadius: borderRadius(),
                      border: Border.all(color: greyE7)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SvgPicture.asset(AppAssets.attachmentSvg,
                          colorFilter:
                              ColorFilter.mode(greyA5, BlendMode.srcIn),
                          width: 15),
                      space(0, width: 6),
                      Flexible(
                          child: Text(
                        data.fileTitle ?? 'Attachment',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: style12Regular().copyWith(color: greyA5),
                      ))
                    ],
                  ),
                ),
              ),
            ),
          }
        ],
      ),
    );
  }

  /// Returns true only after the API confirms a successful submission.
  static Future<bool?> newReplaySheet(int assignmentId, int studentId,
      {bool requireAttachment = false}) async {
    final noteController = TextEditingController();
    File? attachment;
    String? selectedName;
    bool sending = false;
    String? errorText;
    try {
      return await showModalBottomSheet<bool>(
        context: navigatorKey.currentContext!,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (sheetContext) => StatefulBuilder(
          builder: (sheetContext, update) => SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: 20 + MediaQuery.viewInsetsOf(sheetContext).bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                            child: Text(
                          requireAttachment
                              ? 'Submit assignment'
                              : 'Reply to assignment',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        )),
                        IconButton(
                          onPressed: sending
                              ? null
                              : () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: noteController,
                      enabled: !sending,
                      minLines: 2,
                      maxLines: 4,
                      maxLength: 2000,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: 'Message / notes',
                        hintText:
                            'Add details about your submission (optional)',
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: sending
                          ? null
                          : () async {
                              try {
                                final picked =
                                    await FilePicker.platform.pickFiles(
                                  type: FileType.custom,
                                  allowedExtensions: [
                                    'pdf',
                                    'xls',
                                    'xlsx',
                                    'jpg',
                                    'jpeg',
                                    'png',
                                    'webp'
                                  ],
                                  withData: false,
                                );
                                if (picked == null || picked.files.isEmpty) {
                                  return;
                                }
                                final selected = picked.files.single;
                                if (selected.path == null) {
                                  update(() => errorText =
                                      'Unable to access the selected file.');
                                  return;
                                }
                                if (selected.size > 10 * 1024 * 1024) {
                                  update(() => errorText =
                                      'Maximum attachment size is 10 MB.');
                                  return;
                                }
                                update(() {
                                  attachment = File(selected.path!);
                                  selectedName = selected.name;
                                  errorText = null;
                                });
                              } catch (_) {
                                update(() => errorText =
                                    'Could not select a file. Please try again.');
                              }
                            },
                      icon: const Icon(Icons.attach_file),
                      label: Text(selectedName ?? 'Choose PDF, Excel or image'),
                    ),
                    if (selectedName != null)
                      Row(
                        children: [
                          const Icon(Icons.check_circle,
                              size: 18, color: Colors.green),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text(selectedName!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis)),
                          IconButton(
                            tooltip: 'Remove file',
                            onPressed: sending
                                ? null
                                : () => update(() {
                                      attachment = null;
                                      selectedName = null;
                                    }),
                            icon: const Icon(Icons.close, size: 18),
                          ),
                        ],
                      ),
                    const Text(
                        'Supported: PDF, XLS, XLSX, JPG, PNG, WEBP • Max 10 MB',
                        style: TextStyle(fontSize: 12, color: Colors.grey)),
                    if (errorText != null) ...[
                      const SizedBox(height: 8),
                      Text(errorText!,
                          style: const TextStyle(color: Colors.red)),
                    ],
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: sending
                          ? null
                          : () async {
                              if (requireAttachment && attachment == null) {
                                update(() => errorText =
                                    'Please attach your completed assignment.');
                                return;
                              }
                              if (attachment == null &&
                                  noteController.text.trim().isEmpty) {
                                update(() => errorText =
                                    'Enter a message or attach a file.');
                                return;
                              }
                              update(() {
                                sending = true;
                                errorText = null;
                              });
                              final result =
                                  await AssignmentService.submitAssignment(
                                assignmentId,
                                studentId,
                                noteController.text,
                                attachment,
                                originalName: selectedName,
                              );
                              if (!sheetContext.mounted) return;
                              if (result.success) {
                                Navigator.of(sheetContext).pop(true);
                              } else {
                                update(() {
                                  sending = false;
                                  errorText = result.message;
                                });
                              }
                            },
                      icon: sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.cloud_upload_outlined),
                      label: Text(sending
                          ? 'Uploading…'
                          : requireAttachment
                              ? 'Submit assignment'
                              : 'Send reply'),
                      style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF1645D0),
                          padding: const EdgeInsets.symmetric(vertical: 14)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    } finally {
      noteController.dispose();
    }
  }

  static Future setGradeSheet(int historyId, String grade) async {
    TextEditingController titleController = TextEditingController();
    FocusNode titleNode = FocusNode();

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
                  appText.assignmentSubmission,
                  style: style16Bold(),
                ),
                space(10),
                Text(
                  '${appText.passGradeIis} $grade',
                  style: style12Regular().copyWith(color: greyA5),
                ),
                space(20),
                input(titleController, titleNode, appText.grade,
                    isBorder: true,
                    iconPathLeft: AppAssets.starSvg,
                    isNumber: true),
                space(12),
                Center(
                  child: button(
                      onTap: () async {
                        if (titleController.text.trim().isNotEmpty) {
                          state(() {
                            isLoading = true;
                          });

                          bool res = await AssignmentService.setGrade(
                            historyId,
                            int.parse(titleController.text.trim()),
                          );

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
                      text: appText.submit,
                      bgColor: green77(),
                      textColor: Colors.white,
                      isLoading: isLoading),
                ),
                space(28),
              ],
            );
          }),
        );
      },
    ));
  }
}
