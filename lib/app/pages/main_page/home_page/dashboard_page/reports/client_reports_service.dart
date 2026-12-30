import 'dart:convert';

import 'package:webinar/common/utils/constants.dart';
import 'package:webinar/common/utils/http_handler.dart';

enum ClientReportType {
  diagnostic('Diagnostic Reports', 'diagnostic'),
  financial('Financial Reports', 'financial');

  const ClientReportType(this.title, this.key);
  final String title;
  final String key;
}

enum ClientReportStatus {
  notPurchased('No reports yet'),
  paymentPending('Payment pending'),
  verificationRequired('Verification required'),
  preparing('In preparation'),
  ready('Available');

  const ClientReportStatus(this.label);
  final String label;

  static ClientReportStatus parse(Object? value) => switch (value) {
        'not_purchased' => notPurchased,
        'payment_pending' => paymentPending,
        'verification_required' => verificationRequired,
        'preparing' => preparing,
        'ready' => ready,
        _ => throw const FormatException('Unknown report status'),
      };
}

class ClientReportResource {
  const ClientReportResource({required this.kind, required this.title,
    this.member, this.url, this.text});
  final String kind;
  final String title;
  final int? member;
  final String? url;
  final String? text;

  factory ClientReportResource.fromJson(Map<String, dynamic> json) =>
      ClientReportResource(kind: json['kind'] as String, title: json['title'] as String,
        member: json['member'] as int?, url: json['url'] as String?, text: json['text'] as String?);
}

class ClientReportReview {
  const ClientReportReview({required this.rating, required this.text, required this.approved});
  final int rating;
  final String text;
  final bool approved;
  factory ClientReportReview.fromJson(Map<String, dynamic> json) => ClientReportReview(
    rating: json['rating'] as int, text: json['review'] as String,
    approved: json['is_approved'] == true,
  );
}

class ClientReport {
  const ClientReport({required this.status, required this.resources, this.recordId, this.review});
  final ClientReportStatus status;
  final int? recordId;
  final List<ClientReportResource> resources;
  final ClientReportReview? review;

  factory ClientReport.fromJson(Map<String, dynamic> json) => ClientReport(
    status: ClientReportStatus.parse(json['status']), recordId: json['record_id'] as int?,
    resources: (json['resources'] as List<dynamic>).map((item) =>
      ClientReportResource.fromJson(Map<String, dynamic>.from(item as Map))).toList(growable: false),
    review: json['review'] == null ? null : ClientReportReview.fromJson(
      Map<String, dynamic>.from(json['review'] as Map)),
  );
}

class ClientReportsService {
  static const _endpoint = '${Constants.baseUrl}panel/client-reports';

  static Future<Map<ClientReportType, ClientReport>> fetch() async {
    final response = await httpGetWithToken(_endpoint).timeout(const Duration(seconds: 25));
    if (response.statusCode != 200) throw StateError('Unable to load reports');
    final json = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    if (json['success'] != true) throw StateError('Unable to load reports');
    final data = json['data'] as Map<String, dynamic>;
    return {for (final type in ClientReportType.values)
      type: ClientReport.fromJson(Map<String, dynamic>.from(data[type.key] as Map))};
  }

  static Future<ClientReportReview> submitReview(ClientReportType type, int id, int rating, String text) async {
    final response = await httpPostWithToken('$_endpoint/review', {
      'type': type.key, 'record_id': id, 'rating': rating, 'review': text,
    }).timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) throw StateError('Unable to submit review');
    // The existing POST helper has already decoded UTF-8 into a String.
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    if (json['success'] != true) throw StateError('Unable to submit review');
    return ClientReportReview.fromJson(Map<String, dynamic>.from(json['data']['review'] as Map));
  }
}
