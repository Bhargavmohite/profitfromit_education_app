import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart';
import 'package:webinar/common/data/app_data.dart';
import 'package:webinar/common/data/app_language.dart';
import 'package:webinar/locator.dart';
import 'package:webinar/app/models/assignment_model.dart';
import 'package:webinar/app/models/instructor_assignment_model.dart';
import 'package:webinar/common/utils/http_handler.dart';
import '../../../common/enums/error_enum.dart';
import '../../../common/utils/constants.dart';
import '../../../common/utils/error_handler.dart';
import '../../models/chat_model.dart';

class AssignmentService {
  /// Returns an assignment scoped to the authenticated student by the API.
  static Future<AssignmentModel?> getAssignment(int id) async {
    try {
      final response = await httpGetWithToken(
        '${Constants.baseUrl}panel/my_assignments/$id',
        isRedirectingStatusCode: false,
      );
      if (response.statusCode != 200) return null;
      final payload = jsonDecode(response.body);
      if (payload is Map &&
          payload['success'] == true &&
          payload['data'] is Map) {
        return AssignmentModel.fromJson(
          Map<String, dynamic>.from(payload['data'] as Map),
        );
      }
    } catch (_) {
      // The caller displays a user-friendly failure message.
    }
    return null;
  }

  /// Upload the actual attachment as multipart form data. The Laravel update
  /// in this patch is required for the `attachment` field to be persisted.
  static Future<({bool success, String message})> submitAssignment(
      int assignmentId, int studentId, String message, File? attachment,
      {String? originalName}) async {
    try {
      final token = await AppData.getAccessToken();
      if (token.isEmpty) {
        return (
          success: false,
          message: 'Please sign in to submit an assignment.'
        );
      }
      final request = MultipartRequest(
        'POST',
        Uri.parse(
            '${Constants.baseUrl}panel/assignments/$assignmentId/messages'),
      );
      request.headers.addAll({
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
        'x-api-key': Constants.apiKey,
        'x-locale': locator<AppLanguage>().currentLanguage.toLowerCase(),
      });
      request.fields.addAll({
        'message': message.trim().isEmpty
            ? (originalName == null
                ? 'Assignment submission'
                : 'Submitted: $originalName')
            : message.trim(),
        'student_id': studentId.toString(),
      });
      if (attachment != null) {
        if (!await attachment.exists()) {
          return (
            success: false,
            message: 'The selected file is no longer available.'
          );
        }
        if (await attachment.length() > 10 * 1024 * 1024) {
          return (success: false, message: 'Maximum file size is 10 MB.');
        }
        final name = originalName ?? attachment.uri.pathSegments.last;
        final ext = name.split('.').last.toLowerCase();
        if (!{'pdf', 'xls', 'xlsx', 'jpg', 'jpeg', 'png', 'webp'}
            .contains(ext)) {
          return (
            success: false,
            message: 'Choose an Excel, PDF or image file.'
          );
        }
        request.fields['file_title'] =
            name.length > 255 ? name.substring(name.length - 255) : name;
        request.fields['attachment_required'] = '1';
        request.files.add(await MultipartFile.fromPath(
            'attachment', attachment.path,
            filename: request.fields['file_title']));
      }
      final streamed =
          await request.send().timeout(const Duration(seconds: 90));
      final response = await Response.fromStream(streamed);
      dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {}
      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          decoded is Map &&
          decoded['success'] == true) {
        // Do not report an attachment as submitted if Laravel only saved
        // the message text. The server must acknowledge a stored file.
        if (attachment != null) {
          final payload = decoded['data'];
          if (payload is! Map ||
              payload['attachment_saved'] != true ||
              payload['file_title'] == null) {
            return (
              success: false,
              message:
                  'The server did not confirm your attachment. Please contact support before retrying.'
            );
          }
        }
        return (success: true, message: 'Assignment submitted successfully.');
      }
      final messageFromApi = decoded is Map ? decoded['message'] : null;
      return (
        success: false,
        message: messageFromApi is String && messageFromApi.trim().isNotEmpty
            ? messageFromApi
            : 'Submission failed (HTTP ${response.statusCode}). Check attempts, deadline or attachment.',
      );
    } catch (_) {
      return (
        success: false,
        message:
            'Could not upload the assignment. Check your connection and try again.'
      );
    }
  }

  static Future<List<AssignmentModel>> getAssignments() async {
    List<AssignmentModel> data = [];
    try {
      String url = '${Constants.baseUrl}panel/my_assignments';

      Response res = await httpGetWithToken(
        url,
      );

      var jsonResponse = jsonDecode(res.body);

      if (jsonResponse['success']) {
        jsonResponse['data']['assignments'].forEach((json) {
          data.add(AssignmentModel.fromJson(json));
        });

        return data;
      } else {
        ErrorHandler()
            .showError(ErrorEnum.error, jsonResponse, readMessage: true);
        return data;
      }
    } catch (e) {
      return data;
    }
  }

  static Future<InstructorAssignmentModel?>
      getAllAssignmentsInstructor() async {
    try {
      String url = '${Constants.baseUrl}instructor/assignments';

      Response res = await httpGetWithToken(
        url,
      );

      var jsonResponse = jsonDecode(res.body);
      if (jsonResponse['success']) {
        return InstructorAssignmentModel.fromJson(jsonResponse['data']);
      } else {
        ErrorHandler().showError(ErrorEnum.error, jsonResponse);
        return null;
      }
    } catch (e) {
      return null;
    }
  }

  static Future<List<AssignmentModel>> getStudents(int assignmentId) async {
    List<AssignmentModel> data = [];

    try {
      String url =
          '${Constants.baseUrl}instructor/assignments/$assignmentId/students';

      Response res = await httpGetWithToken(
        url,
      );

      var jsonResponse = jsonDecode(res.body);
      if (jsonResponse['success']) {
        jsonResponse['data'].forEach((json) {
          data.add(AssignmentModel.fromJson(json));
        });

        return data;
      } else {
        ErrorHandler().showError(ErrorEnum.error, jsonResponse);
        return data;
      }
    } catch (e) {
      return data;
    }
  }

  static Future<bool> setGrade(int historyId, int grade) async {
    try {
      String url =
          '${Constants.baseUrl}instructor/assignments/histories/$historyId/rate';

      Response res = await httpPostWithToken(url, {"grade": grade});

      var jsonResponse = jsonDecode(res.body);

      if (jsonResponse['success']) {
        ErrorHandler()
            .showError(ErrorEnum.success, jsonResponse, readMessage: true);
        return true;
      } else {
        ErrorHandler().showError(ErrorEnum.error, jsonResponse);
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  static Future<List<ChatModel>> getHistory(
      int assignmentId, int studentId) async {
    List<ChatModel> data = [];

    try {
      String url =
          '${Constants.baseUrl}panel/assignments/$assignmentId/messages?student_id=$studentId';

      Response res = await httpGetWithToken(
        url,
      );

      var jsonResponse = jsonDecode(res.body);
      if (jsonResponse['success']) {
        jsonResponse['data'].forEach((json) {
          data.add(ChatModel.fromJson(json));
        });

        return data;
      } else {
        ErrorHandler().showError(ErrorEnum.error, jsonResponse);
        return data;
      }
    } catch (e) {
      return data;
    }
  }

  static Future<bool> newQuestion(
      int id, String fileTitle, String desc, File? file, int studentId) async {
    final result = await submitAssignment(id, studentId, desc, file);
    if (!result.success) {
      ErrorHandler().showError(ErrorEnum.error, {'message': result.message},
          readMessage: true);
    }
    return result.success;
  }
}
