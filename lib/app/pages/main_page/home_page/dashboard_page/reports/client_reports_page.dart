import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webinar/app/pages/main_page/home_page/financial_planning_page/financial_planning_page.dart';
import 'package:webinar/app/pages/main_page/home_page/portfolio_diagnosis_page/portfolio_diagnosis_page.dart';
import 'package:webinar/app/pages/main_page/home_page/support_message_page/support_message_page.dart';

import 'client_reports_service.dart';

const _blue = Color(0xFF0D3CCF);
const _navy = Color(0xFF102B72);
const _ink = Color(0xFF17233F);
const _muted = Color(0xFF596780);
const _background = Color(0xFFF5F7FC);
const _border = Color(0xFFE7EBF4);
const _green = Color(0xFF087F69);
const _gold = Color(0xFFB66C00);
const _purple = Color(0xFF6556CE);

Color _accent(ClientReportType type) => type == ClientReportType.diagnostic ? _green : _blue;
IconData _typeIcon(ClientReportType type) => type == ClientReportType.diagnostic
    ? Icons.monitor_heart_outlined : Icons.account_balance_wallet_outlined;
String _description(ClientReportType type) => type == ClientReportType.diagnostic
    ? 'Portfolio analysis & live trackers' : 'Financial plans & guidance';

Color _statusColor(ClientReportStatus? status) => switch (status) {
  ClientReportStatus.ready => _green,
  ClientReportStatus.preparing || ClientReportStatus.paymentPending || ClientReportStatus.verificationRequired => _gold,
  _ => _muted,
};

BoxDecoration _card({Color color = Colors.white}) => BoxDecoration(
  color: color, borderRadius: BorderRadius.circular(18), border: Border.all(color: _border),
  boxShadow: const [BoxShadow(color: Color(0x08102346), blurRadius: 14, offset: Offset(0, 5))],
);

Widget _badge(String label, Color color) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
  decoration: BoxDecoration(color: color.withValues(alpha: .09), borderRadius: BorderRadius.circular(20)),
  child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
);

/// Embedded in the existing DashboardPage. Loads separately from learning statistics.
class ClientReportsSection extends StatefulWidget {
  const ClientReportsSection({super.key, required this.refreshVersion});
  final int refreshVersion;
  @override
  State<ClientReportsSection> createState() => _ClientReportsSectionState();
}

class _ClientReportsSectionState extends State<ClientReportsSection> {
  Map<ClientReportType, ClientReport>? _reports;
  bool _loading = true;
  bool _failed = false;
  int _generation = 0;

  @override
  void initState() { super.initState(); _load(); }
  @override
  void didUpdateWidget(covariant ClientReportsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshVersion != widget.refreshVersion) _load();
  }

  Future<void> _load() async {
    final request = ++_generation;
    setState(() { _loading = true; _failed = false; _reports = null; });
    try {
      final reports = await ClientReportsService.fetch();
      if (!mounted || request != _generation) return;
      setState(() { _reports = reports; _loading = false; });
    } catch (_) {
      if (!mounted || request != _generation) return;
      setState(() { _failed = true; _loading = false; });
    }
  }

  Future<void> _open(ClientReportType type) async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(
      builder: (_) => ClientReportsPage(type: type),
    ));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(children: [
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Reports', style: TextStyle(color: _ink, fontSize: 18, fontWeight: FontWeight.w800)),
          SizedBox(height: 4),
          Text('Your personalized advisory resources', style: TextStyle(color: _muted, fontSize: 12)),
        ])),
        IconButton(onPressed: _loading ? null : _load, tooltip: 'Refresh reports',
          icon: const Icon(Icons.refresh_rounded, color: _blue)),
      ]),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, constraints) {
        final cards = ClientReportType.values.map((type) => _dashboardCard(type)).toList();
        if (constraints.maxWidth < 315 || MediaQuery.textScalerOf(context).scale(14) > 18) {
          return Column(children: [cards[0], const SizedBox(height: 12), cards[1]]);
        }
        return IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: cards[0]), const SizedBox(width: 12), Expanded(child: cards[1]),
        ]));
      }),
    ],
  );

  Widget _dashboardCard(ClientReportType type) {
    final report = _reports?[type];
    final accent = _accent(type);
    final status = report?.status;
    final label = _loading ? 'Checking…' : _failed ? 'Tap to retry' : status?.label ?? 'Unavailable';
    return Material(color: Colors.white, shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18), side: const BorderSide(color: _border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: () => _open(type), child: Padding(
        padding: const EdgeInsets.all(13), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 42, height: 42, decoration: BoxDecoration(
              color: accent.withValues(alpha: .10), borderRadius: BorderRadius.circular(13)),
              child: Icon(_typeIcon(type), color: accent, size: 23)),
            const Spacer(), Icon(Icons.arrow_outward_rounded, size: 16, color: accent),
          ]),
          const SizedBox(height: 13),
          Text(type.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _ink)),
          const SizedBox(height: 5),
          Text(_description(type), style: const TextStyle(fontSize: 11, height: 1.4, color: _muted)),
          const SizedBox(height: 12),
          _badge(label, _statusColor(status)),
          if (status == ClientReportStatus.ready) ...[
            const SizedBox(height: 8),
            Text('${report!.resources.length} resource(s)', style: const TextStyle(fontSize: 11, color: _muted)),
          ],
        ]),
      )),
    );
  }
}

class ClientReportsPage extends StatefulWidget {
  const ClientReportsPage({super.key, required this.type});
  final ClientReportType type;
  @override
  State<ClientReportsPage> createState() => _ClientReportsPageState();
}

class _ClientReportsPageState extends State<ClientReportsPage> {
  ClientReport? _report;
  bool _loading = true;
  bool _failed = false;
  int _generation = 0;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final request = ++_generation;
    setState(() { _loading = true; _failed = false; _report = null; });
    try {
      final reports = await ClientReportsService.fetch();
      if (!mounted || request != _generation) return;
      setState(() { _report = reports[widget.type]!; _loading = false; });
    } catch (_) {
      if (!mounted || request != _generation) return;
      setState(() { _loading = false; _failed = true; });
    }
  }

  Future<void> _openService() async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) =>
      widget.type == ClientReportType.diagnostic ? const PortfolioDiagnosisPage() : const FinancialPlanningPage()));
    if (mounted) _load();
  }

  void _support() => Navigator.of(context).push<void>(MaterialPageRoute<void>(
    builder: (_) => const SupportMessagePage(),
  ));

  Future<void> _openResource(ClientReportResource resource) async {
    if (resource.kind == 'written') {
      await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => Scaffold(
        backgroundColor: _background, appBar: AppBar(title: Text(resource.title)),
        body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
          Container(padding: const EdgeInsets.all(20), decoration: _card(), child: SelectableText(
            resource.text ?? '', style: const TextStyle(color: _ink, fontSize: 15, height: 1.6))),
        ])),
      )));
      return;
    }
    final url = Uri.tryParse(resource.url ?? '');
    try {
      if (url == null || url.scheme != 'https' || url.host.isEmpty || url.userInfo.isNotEmpty ||
          !await launchUrl(url, mode: LaunchMode.externalApplication)) {
        throw StateError('Cannot open resource');
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to open this resource. Please contact support.')));
    }
  }

  Future<void> _review(ClientReport report) async {
    final id = report.recordId;
    if (id == null) return;
    final result = await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(builder: (_) =>
      ClientReportReviewPage(type: widget.type, recordId: id)));
    if (mounted && result == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return Scaffold(backgroundColor: _background,
      appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white, foregroundColor: _ink,
        elevation: 0, centerTitle: true, title: Text(widget.type.title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
      body: SafeArea(child: RefreshIndicator(onRefresh: _load, color: _blue,
        child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(18, 18, 18, 32), children: [
            _hero(report), const SizedBox(height: 18),
            if (_loading) Container(padding: const EdgeInsets.all(40), decoration: _card(), child: const Column(children: [
              CircularProgressIndicator(color: _blue), SizedBox(height: 15), Text('Checking your reports…', style: TextStyle(color: _muted)),
            ])) else if (_failed || report == null) _message(Icons.cloud_off_outlined, 'Unable to load reports',
              'Your reports could not be checked. Please try again.', 'Retry', _load)
            else if (report.status == ClientReportStatus.ready) ...[
              const Text('Your report resources', style: TextStyle(color: _ink, fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 5), const Text('Open your personalized analysis and guidance.', style: TextStyle(color: _muted, fontSize: 13)),
              const SizedBox(height: 15), ..._resources(report), const SizedBox(height: 18), _feedback(report),
            ] else ...[
              _empty(report.status), const SizedBox(height: 14),
              _preview(),
            ],
            const SizedBox(height: 18), _supportCard(),
          ]),
        )),
      )),
    );
  }

  Widget _hero(ClientReport? report) => Container(
    padding: const EdgeInsets.all(21), decoration: BoxDecoration(borderRadius: BorderRadius.circular(23),
      gradient: LinearGradient(colors: widget.type == ClientReportType.diagnostic
        ? const [Color(0xFF086F67), Color(0xFF10434B)] : const [_blue, _navy],
        begin: Alignment.topLeft, end: Alignment.bottomRight)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Container(width: 44, height: 44, decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(14)), child: Icon(_typeIcon(widget.type), color: Colors.white, size: 25)),
        const Spacer(), if (report != null) Flexible(child: _badge(report.status.label, Colors.white))]),
      const SizedBox(height: 17), Text(widget.type == ClientReportType.diagnostic ? 'Understand your portfolio' : 'Your financial roadmap',
        style: const TextStyle(color: Colors.white, fontSize: 24, height: 1.2, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8), Text(widget.type == ClientReportType.diagnostic
        ? 'Access your portfolio diagnosis, trackers and analyst guidance in one place.'
        : 'Access your personalized financial plan, presentation and video guidance in one place.',
        style: const TextStyle(color: Color(0xFFE3EBF8), fontSize: 13, height: 1.5)),
    ]),
  );

  Widget _empty(ClientReportStatus status) => switch (status) {
    ClientReportStatus.notPurchased => _message(Icons.folder_open_outlined, 'No reports available yet',
      'Your personalized reports will appear here once your service is purchased and our team has prepared them.',
      'Explore service', _openService),
    ClientReportStatus.paymentPending => _message(Icons.receipt_long_outlined, 'Payment not confirmed',
      'We have not received a confirmed payment for this service. If you have already paid, please contact support.',
      'Contact support', _support),
    ClientReportStatus.verificationRequired => _message(Icons.verified_user_outlined, 'Payment verification required',
      'Your service record needs payment verification. Our support team can help confirm your access.', 'Contact support', _support),
    ClientReportStatus.preparing => _message(Icons.hourglass_top_rounded, 'Your report is being prepared',
      'Payment has been recorded. Your resources will appear here as soon as they are available.', 'Check for updates', _load),
    ClientReportStatus.ready => const SizedBox.shrink(),
  };

  Widget _message(IconData icon, String title, String text, String action, VoidCallback onTap) => Container(
    padding: const EdgeInsets.all(22), decoration: _card(), child: Column(children: [
      Container(width: 66, height: 66, decoration: BoxDecoration(color: _accent(widget.type).withValues(alpha: .09), shape: BoxShape.circle),
        child: Icon(icon, color: _accent(widget.type), size: 32)),
      const SizedBox(height: 16), Text(title, textAlign: TextAlign.center,
        style: const TextStyle(color: _ink, fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8), Text(text, textAlign: TextAlign.center,
        style: const TextStyle(color: _muted, fontSize: 13, height: 1.55)), const SizedBox(height: 20),
      SizedBox(width: double.infinity, child: FilledButton(onPressed: onTap, style: FilledButton.styleFrom(
        backgroundColor: _accent(widget.type), padding: const EdgeInsets.symmetric(vertical: 14)), child: Text(action))),
    ]),
  );

  Widget _preview() => Container(padding: const EdgeInsets.all(17), decoration: _card(), child: Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('What you can access', style: TextStyle(color: _ink, fontSize: 15, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      for (final item in (widget.type == ClientReportType.diagnostic
        ? const [('document', 'Diagnostic reports'), ('spreadsheet', 'Spreadsheets & live trackers'), ('presentation', 'Presentation decks'), ('video', 'Audio & video guidance')]
        : const [('document', 'Financial Plan PDF Report'), ('presentation', 'Financial Plan Presentation Deck'), ('video', 'Financial Plan Video Tutorial')]))
        Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(children: [
          Icon(_resourceIcon(item.$1), color: _resourceColor(item.$1), size: 21), const SizedBox(width: 12),
          Expanded(child: Text(item.$2, style: const TextStyle(color: _muted, fontSize: 13))),
          const Icon(Icons.lock_outline_rounded, size: 16, color: _muted),
        ])),
    ],
  ));

  List<Widget> _resources(ClientReport report) {
    final sections = <int?, List<ClientReportResource>>{};
    for (final resource in report.resources) { (sections[resource.member] ??= []).add(resource); }
    return [for (final group in sections.entries) ...[
      if (group.key != null) Padding(padding: const EdgeInsets.only(top: 9, bottom: 9), child: Text('Family member ${group.key}',
        style: const TextStyle(color: _ink, fontSize: 14, fontWeight: FontWeight.w800))),
      for (final resource in group.value) Padding(padding: const EdgeInsets.only(bottom: 11), child: _resourceTile(resource)),
    ],
    // Financial reports retain their three website categories even when a particular file is not uploaded.
    if (widget.type == ClientReportType.financial)
      for (final entry in const [('document', 'Financial Plan PDF Report'), ('presentation', 'Financial Plan Presentation Deck'), ('video', 'Financial Plan Video Tutorial')])
        if (!report.resources.any((r) => r.kind == entry.$1)) Padding(padding: const EdgeInsets.only(bottom: 11),
          child: _resourceTile(ClientReportResource(kind: entry.$1, title: entry.$2), unavailable: true)),
    ];
  }

  Widget _resourceTile(ClientReportResource resource, {bool unavailable = false}) {
    final accent = _resourceColor(resource.kind);
    return Material(color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: _border)), clipBehavior: Clip.antiAlias, child: InkWell(
      onTap: unavailable ? null : () => _openResource(resource), child: Row(children: [
        Container(width: 4, height: 78, color: accent), const SizedBox(width: 12),
        Container(width: 44, height: 44, decoration: BoxDecoration(color: accent.withValues(alpha: .09), borderRadius: BorderRadius.circular(12)),
          child: Icon(_resourceIcon(resource.kind), color: accent, size: 23)), const SizedBox(width: 12),
        Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 13), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(resource.kind.toUpperCase(), style: TextStyle(color: accent, fontSize: 10, letterSpacing: .5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4), Text(resource.title, style: const TextStyle(color: _ink, fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4), Text(unavailable ? 'Not available yet' : 'Tap to open', style: const TextStyle(color: _muted, fontSize: 11)),
        ]))), const SizedBox(width: 8), Icon(unavailable ? Icons.lock_outline_rounded : Icons.open_in_new_rounded, size: 19,
          color: unavailable ? _muted : accent), const SizedBox(width: 14),
      ]),
    ));
  }

  Widget _feedback(ClientReport report) => Container(padding: const EdgeInsets.all(22), decoration: _card(), child: Column(children: [
    Container(width: 58, height: 58, decoration: const BoxDecoration(color: Color(0xFFFFF5D9), shape: BoxShape.circle),
      child: const Icon(Icons.star_rounded, color: Color(0xFFE8A100), size: 34)), const SizedBox(height: 12),
    Text(report.review == null ? 'Your Feedback Matters' : 'Thank you for your feedback', textAlign: TextAlign.center,
      style: const TextStyle(color: _ink, fontSize: 18, fontWeight: FontWeight.w800)), const SizedBox(height: 8),
    if (report.review == null) ...[
      const Text('Help us improve our analysis and provide a better experience.', textAlign: TextAlign.center,
        style: TextStyle(color: _muted, height: 1.5, fontSize: 13)), const SizedBox(height: 17),
      SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: () => _review(report),
        style: FilledButton.styleFrom(backgroundColor: _green, padding: const EdgeInsets.symmetric(vertical: 14)),
        icon: const Icon(Icons.rate_review_outlined), label: const Text('Add Review'))),
    ] else ...[
      Wrap(children: List.generate(5, (i) => Icon(i < report.review!.rating ? Icons.star_rounded : Icons.star_border_rounded,
        color: _gold, size: 24))), const SizedBox(height: 8),
      Text(report.review!.text, textAlign: TextAlign.center, style: const TextStyle(color: _muted, fontSize: 13, height: 1.5)),
      const SizedBox(height: 10), _badge(report.review!.approved ? 'Review submitted' : 'Submitted for moderation', _green),
    ],
  ]));

  Widget _supportCard() => OutlinedButton.icon(onPressed: _support, icon: const Icon(Icons.support_agent_rounded),
    style: OutlinedButton.styleFrom(foregroundColor: _blue, padding: const EdgeInsets.symmetric(vertical: 14),
      side: const BorderSide(color: _border)), label: const Text('Need assistance? Contact Support'));
}

IconData _resourceIcon(String kind) => switch (kind) {
  'document' => Icons.picture_as_pdf_outlined, 'presentation' => Icons.slideshow_outlined,
  'spreadsheet' => Icons.table_chart_outlined, 'audio' => Icons.headphones_rounded,
  'video' => Icons.play_circle_outline_rounded, _ => Icons.description_outlined,
};
Color _resourceColor(String kind) => switch (kind) {
  'document' => const Color(0xFFC1384B), 'presentation' => _gold,
  'spreadsheet' => _green, 'video' => _purple, 'audio' => const Color(0xFF007D9D), _ => _blue,
};

class ClientReportReviewPage extends StatefulWidget {
  const ClientReportReviewPage({super.key, required this.type, required this.recordId});
  final ClientReportType type;
  final int recordId;
  @override
  State<ClientReportReviewPage> createState() => _ClientReportReviewPageState();
}

class _ClientReportReviewPageState extends State<ClientReportReviewPage> {
  final _text = TextEditingController();
  final _form = GlobalKey<FormState>();
  int _rating = 0;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() { _text.dispose(); super.dispose(); }

  Future<void> _submit() async {
    if (_submitting) return;
    final valid = _form.currentState?.validate() ?? false;
    if (_rating == 0 || !valid) {
      setState(() => _error = _rating == 0 ? 'Please select a star rating.' : null);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() { _submitting = true; _error = null; });
    try {
      await ClientReportsService.submitReview(widget.type, widget.recordId, _rating, _text.text.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Review submitted successfully.')));
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() { _submitting = false; _error = 'Unable to submit. Please retry or refresh your report.'; });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: _background,
    appBar: AppBar(title: const Text('Add Review'), foregroundColor: _ink, backgroundColor: Colors.white, surfaceTintColor: Colors.white),
    body: SafeArea(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 600), child: ListView(
      padding: const EdgeInsets.all(18), children: [Container(padding: const EdgeInsets.all(20), decoration: _card(), child: Form(key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Icon(Icons.star_rounded, color: Color(0xFFE8A100), size: 48), const SizedBox(height: 12),
          const Text('How was your experience?', textAlign: TextAlign.center,
            style: TextStyle(color: _ink, fontSize: 20, fontWeight: FontWeight.w800)), const SizedBox(height: 7),
          Text(widget.type.title, textAlign: TextAlign.center, style: const TextStyle(color: _muted, fontSize: 13)),
          const SizedBox(height: 18), Wrap(alignment: WrapAlignment.center, children: List.generate(5, (index) => IconButton(
            onPressed: _submitting ? null : () => setState(() { _rating = index + 1; _error = null; }),
            tooltip: '${index + 1} star${index == 0 ? '' : 's'}', icon: Icon(index < _rating ? Icons.star_rounded : Icons.star_border_rounded,
              color: _gold, size: 30))),),
          const SizedBox(height: 15), TextFormField(controller: _text, enabled: !_submitting, maxLength: 1000, maxLines: 5,
            decoration: InputDecoration(labelText: 'Your feedback', hintText: 'Tell us about your experience…', alignLabelWithHint: true,
              filled: true, fillColor: _background, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
            validator: (value) => (value ?? '').trim().isEmpty ? 'Please enter your feedback.' : null),
          const Text('Feedback is submitted for moderation. Please avoid including confidential financial information.',
            style: TextStyle(color: _muted, fontSize: 12, height: 1.5)),
          if (_error != null) ...[const SizedBox(height: 12), Text(_error!, style: const TextStyle(color: Colors.redAccent))],
          const SizedBox(height: 20), FilledButton(onPressed: _submitting ? null : _submit,
            style: FilledButton.styleFrom(backgroundColor: _green, padding: const EdgeInsets.symmetric(vertical: 15)),
            child: _submitting ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Submit Review')),
        ]))),
      ],
    )))),
  );
}
