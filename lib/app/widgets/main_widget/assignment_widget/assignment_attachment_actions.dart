import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:webinar/common/data/app_data.dart';
import 'package:webinar/common/data/app_language.dart';
import 'package:webinar/common/utils/constants.dart';
import 'package:webinar/locator.dart';

/// Assignment-only file viewer/downloader. Does not request legacy storage
/// permissions, which can block downloads on recent Android/iOS versions.
class AssignmentAttachmentActions {
  static const _brand = Color(0xFF1645D0);

  static Future<void> open(BuildContext context, String url, String title,
      {bool save = false}) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      _notify(context, 'This attachment does not have a valid download link.');
      return;
    }

    final cancelToken = CancelToken();
    final progress = ValueNotifier<int>(0);
    bool dialogOpen = true;
    final dialogFuture = showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Downloading attachment'),
        content: ValueListenableBuilder<int>(
          valueListenable: progress,
          builder: (_, value, __) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 14),
              LinearProgressIndicator(value: value == 0 ? null : value / 100),
              const SizedBox(height: 8),
              Text(value == 0 ? 'Connecting…' : '$value%'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              cancelToken.cancel('User cancelled attachment download');
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Cancel'),
          ),
        ],
      ),
    ).whenComplete(() => dialogOpen = false);

    File? target;
    try {
      final urlName = uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
      const supported = {'pdf', 'xls', 'xlsx', 'png', 'jpg', 'jpeg', 'webp'};
      final titleExt = title.split('.').last.toLowerCase();
      final urlExt = urlName.split('.').last.toLowerCase();
      final rawName = supported.contains(titleExt)
          ? title
          : supported.contains(urlExt)
              ? urlName
              : title;
      final name = rawName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final safeName = name.isEmpty ? 'assignment_attachment' : name;
      final directory = Directory(
          '${(await getApplicationDocumentsDirectory()).path}/assignment_attachments');
      await directory.create(recursive: true);
      // A stable, collision-resistant prefix avoids overwriting files with the
      // same name from different assignments.
      final hash = uri
          .toString()
          .codeUnits
          .fold<int>(0, (acc, code) => (acc * 31 + code) & 0x7fffffff);
      target = File('${directory.path}/${hash}_$safeName');
      if (!await target.exists() || await target.length() == 0) {
        final token = await AppData.getAccessToken();
        final isOurHost = uri.host.toLowerCase() ==
            Uri.parse(Constants.dommain).host.toLowerCase();
        await Dio().downloadUri(
          uri,
          target.path,
          cancelToken: cancelToken,
          options: Options(
            followRedirects: true,
            receiveTimeout: const Duration(seconds: 60),
            sendTimeout: const Duration(seconds: 30),
            headers: {
              if (isOurHost && token.isNotEmpty)
                'Authorization': 'Bearer $token',
              if (isOurHost) 'x-api-key': Constants.apiKey,
              if (isOurHost)
                'x-locale':
                    locator<AppLanguage>().currentLanguage.toLowerCase(),
            },
          ),
          onReceiveProgress: (received, total) {
            if (total > 0 && !cancelToken.isCancelled) {
              progress.value = (received * 100 ~/ total).clamp(0, 100).toInt();
            }
          },
        );
      }
      if (cancelToken.isCancelled) return;
      if (await target.length() == 0) {
        throw Exception('Downloaded file is empty');
      }
      if (dialogOpen && context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      await dialogFuture;
      if (!context.mounted) return;
      if (save) {
        // Shares the downloaded file to Files, Drive, a file manager, etc.
        await Share.shareXFiles([XFile(target.path)], subject: title);
      } else {
        await _view(context, target, title);
      }
    } on DioException catch (error) {
      if (dialogOpen && context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      await dialogFuture;
      if (!CancelToken.isCancel(error) && context.mounted) {
        _notify(context,
            'Download failed. Check the attachment link or your connection.');
      }
    } catch (_) {
      if (dialogOpen && context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      await dialogFuture;
      if (!cancelToken.isCancelled && context.mounted) {
        _notify(context, 'Unable to open this attachment. Try again.');
      }
    } finally {
      progress.dispose();
    }
  }

  static Future<void> _view(
      BuildContext context, File file, String title) async {
    final ext = file.path.split('.').last.toLowerCase();
    if (ext == 'pdf' || {'png', 'jpg', 'jpeg', 'webp'}.contains(ext)) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog(
          insetPadding: const EdgeInsets.all(14),
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .8,
            width: double.infinity,
            child: Column(
              children: [
                ListTile(
                  title:
                      Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: IconButton(
                    tooltip: 'Close preview',
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ),
                Expanded(
                  child: ext == 'pdf'
                      ? SfPdfViewer.file(file)
                      : InteractiveViewer(
                          child: Center(child: Image.file(file))),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.ios_share),
                  onPressed: () =>
                      Share.shareXFiles([XFile(file.path)], subject: title),
                  label: const Text('Save / Share'),
                ),
              ],
            ),
          ),
        ),
      );
    } else {
      // Excel files require an installed spreadsheet app; Save/Share works
      // even if no spreadsheet viewer is installed.
      final result = await OpenFile.open(file.path);
      if (result.type != ResultType.done && context.mounted) {
        _notify(context,
            'No compatible viewer found. Use Download to save or share this file.');
      }
    }
  }

  static void _notify(BuildContext context, String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      backgroundColor: _brand,
    ));
  }
}
