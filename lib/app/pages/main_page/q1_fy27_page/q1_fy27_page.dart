import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'q2_data.dart';

// Keep the existing route/class so existing navigation and deep links continue to work.
class Q1FY27Page extends StatefulWidget {
  const Q1FY27Page({super.key});
  static const String pageName = '/q1-fy27';
  @override
  State<Q1FY27Page> createState() => _QuarterlyPageState();
}

const _navy = Color(0xFF0B1B3F);
const _blue = Color(0xFF2547D0);
const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _line = Color(0xFFE3E8F2);
const _bg = Color(0xFFF4F6FB);
const _positive = Color(0xFF0E7956);
const _negative = Color(0xFFBC3030);
final _fmt = NumberFormat('#,##0.00', 'en_IN');
final _whole = NumberFormat('#,##0', 'en_IN');
String _amount(double? v) => v == null ? '—' : _fmt.format(v);
String _pct(double? v, {bool signed = true}) => v == null
    ? '—'
    : '${signed && v > 0 ? '+' : ''}${(v * 100).toStringAsFixed(1)}%';
Color _tone(double? v) => v == null || v == 0
    ? _muted
    : v > 0
        ? _positive
        : _negative;
String _bps(double? v) =>
    v == null ? '—' : '${v > 0 ? '+' : ''}${v.toStringAsFixed(0)} bps';

class _QuarterlyPageState extends State<Q1FY27Page> {
  late Future<Q2Data> _future;
  EarningsPeriod _period = EarningsPeriod.q2;
  int _tab = 0;
  String _sector = '', _industry = '', _basket = '', _search = '';
  String _sort = 'Market cap';
  int _shown = 25;
  final _searchController = TextEditingController();
  final _scroll = ScrollController();
  static const _tabs = [
    'Market pulse',
    'Sectors',
    'Industries',
    'Companies',
    'PFI baskets',
    'Indices',
    'Trends',
    'Data notes'
  ];
  static const _icons = [
    Icons.space_dashboard_outlined,
    Icons.donut_large_outlined,
    Icons.factory_outlined,
    Icons.business_outlined,
    Icons.layers_outlined,
    Icons.stacked_bar_chart,
    Icons.show_chart,
    Icons.info_outline
  ];
  @override
  void initState() {
    super.initState();
    _future = loadQ2();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _reload() => setState(() {
        _future = loadQ2();
      });
  void _open(int tab,
      {String sector = '', String industry = '', String basket = ''}) {
    setState(() {
      _tab = tab;
      _sector = sector;
      _industry = industry;
      _basket = basket;
      _search = '';
      _searchController.clear();
      _shown = 25;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _navy,
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          titleSpacing: 0,
          title: const Text('Q2 FY27',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
          actions: [
            IconButton(
                onPressed: _reload,
                tooltip: 'Refresh data',
                icon: const Icon(Icons.refresh_rounded))
          ],
        ),
        body: SafeArea(
          top: false,
          child: FutureBuilder<Q2Data>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    CircularProgressIndicator(color: _blue),
                    SizedBox(height: 16),
                    Text('Loading earnings intelligence…')
                  ]));
                }
                if (snap.hasError || !snap.hasData) {
                  return Center(
                      child: Padding(
                          padding: const EdgeInsets.all(28),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.cloud_off_outlined,
                                size: 48, color: _muted),
                            const SizedBox(height: 14),
                            const Text('Unable to load quarterly results',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 18)),
                            const SizedBox(height: 8),
                            const Text(
                                'Please check your connection and try again. The dashboard will not display older results as Q2 data.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: _muted)),
                            const SizedBox(height: 18),
                            FilledButton(
                                onPressed: _reload, child: const Text('Retry'))
                          ])));
                }
                final data = snap.data!;
                // Give the header the entire available width, not its text's width.
                // Use one vertical scroll view so the controls cannot push content off
                // short screens or overflow when accessibility text is enlarged.
                return ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.only(bottom: 28),
                  children: [
                    _terminalHeader(),
                    _moduleNavigation(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ..._content(data),
                          const SizedBox(height: 14),
                          _panel(Text(
                              'Source: ${data.source}\nFinancial amounts in ₹ crore. Historical reporting data, not live prices. Educational research only; not an investment recommendation.',
                              style: const TextStyle(
                                  color: _muted, fontSize: 11, height: 1.55))),
                        ],
                      ),
                    ),
                  ],
                );
              }),
        ),
      );

  Widget _terminalHeader() => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomRight,
            colors: [_navy, Color(0xFF172F60)],
          ),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('PROFIT FROM IT / EQUITY INTELLIGENCE',
                style: TextStyle(
                    color: Color(0xFFB6C8F5),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .8,
                    height: 1.4)),
            const SizedBox(height: 6),
            const Text('India Earnings Terminal',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 22,
                    height: 1.2)),
            const SizedBox(height: 14),
            _periodSelector(),
          ],
        ),
      );

  Widget _periodSelector() => LayoutBuilder(builder: (context, constraints) {
        const gap = 6.0;
        final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
        final effectiveWidth = constraints.maxWidth / (scale > 1 ? scale : 1);
        final columns = effectiveWidth >= 270 ? 3 : 1;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: EarningsPeriod.values.map((p) {
            final selected = p == _period;
            return SizedBox(
              width: width,
              child: Semantics(
                selected: selected,
                child: Material(
                  color: selected
                      ? const Color(0xFFE8EEFF)
                      : const Color(0xFF203A6A),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                        color: selected
                            ? Colors.transparent
                            : const Color(0xFF37517E)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => setState(() {
                      _period = p;
                      _shown = 25;
                    }),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 46),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 10),
                        child: Center(
                            child: Text(p.title,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: selected ? _navy : Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    height: 1.2))),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      });

  Widget _moduleNavigation() => Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: _line)),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: LayoutBuilder(builder: (context, constraints) {
              const gap = 6.0;
              final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
              final effectiveWidth =
                  constraints.maxWidth / (scale > 1 ? scale : 1);
              final columns = effectiveWidth >= 720
                  ? 8
                  : effectiveWidth >= 288
                      ? 4
                      : 2;
              final width =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              // Every module fits inside the viewport. Labels can wrap, and a
              // smaller column count is used on narrow or large-text displays.
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: List.generate(_tabs.length, (i) {
                  final selected = _tab == i;
                  final foreground = selected ? Colors.white : _ink;
                  return SizedBox(
                    width: width,
                    child: Semantics(
                      selected: selected,
                      child: Material(
                        color: selected ? _blue : const Color(0xFFF6F8FC),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                          side: BorderSide(color: selected ? _blue : _line),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _open(i),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 66),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 8),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(_icons[i],
                                      size: 19,
                                      color: selected ? Colors.white : _muted),
                                  const SizedBox(height: 5),
                                  Text(_tabs[i],
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: foreground,
                                          height: 1.2)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              );
            }),
          ),
        ),
      );

  List<Widget> _content(Q2Data d) {
    switch (_tab) {
      case 0:
        return _overview(d);
      case 1:
        return _groups(d, 'sec');
      case 2:
        return _groups(d, 'ind');
      case 3:
        return _companies(d);
      case 4:
        return _baskets(d);
      case 5:
        return _indices(d);
      case 6:
        return _trends(d);
      default:
        return _notes(d);
    }
  }

  Widget _panel(Widget child, {Color color = Colors.white}) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _line)),
      child: child);
  Widget _heading(String title, String sub) => Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(
                fontSize: 21, fontWeight: FontWeight.w800, color: _ink)),
        const SizedBox(height: 4),
        Text(sub,
            style: const TextStyle(fontSize: 12, color: _muted, height: 1.4))
      ]));
  Widget _metric(String title, String value,
          {String note = '', Color color = _ink}) =>
      _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(
                fontSize: 11, color: _muted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text(value,
            style: TextStyle(
                fontSize: 20, fontWeight: FontWeight.w800, color: color)),
        if (note.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(note,
              style: const TextStyle(color: _muted, fontSize: 10, height: 1.3))
        ]
      ]));
  Widget _pair(Widget a, Widget b) =>
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: a),
        const SizedBox(width: 10),
        Expanded(child: b)
      ]);
  Widget _breadth(String title, double? value, int count) =>
      _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13))),
          Text(_pct(value, signed: false),
              style: const TextStyle(fontWeight: FontWeight.w800, color: _blue))
        ]),
        const SizedBox(height: 9),
        LinearProgressIndicator(
            value: value ?? 0,
            minHeight: 7,
            color: _positive,
            backgroundColor: _line,
            borderRadius: BorderRadius.circular(8)),
        const SizedBox(height: 6),
        Text('$count comparable companies',
            style: const TextStyle(color: _muted, fontSize: 11))
      ]));
  List<Widget> _overview(Q2Data d) {
    final a = EarningsAggregate(d.companies, _period);
    final sectorCount = d.companies.map((c) => label(c, 'sec')).toSet().length;
    final industryCount =
        d.companies.map((c) => label(c, 'ind')).toSet().length;
    final k = _period.keys;
    final ranked = d.companies
        .where((c) => number(c[k[2]]) != null && number(c[k[3]]) != null)
        .toList()
      ..sort((a, b) => (number(b[k[2]])! - number(b[k[3]])!)
          .compareTo(number(a[k[2]])! - number(a[k[3]])!));
    final top = ranked
        .take(5)
        .where((c) => number(c[k[2]])! > number(c[k[3]])!)
        .toSet();
    final ex =
        EarningsAggregate(d.companies.where((c) => !top.contains(c)), _period);
    final groups = _group(d.companies, 'sec');
    final entries = groups.entries.toList()
      ..sort((a, b) => _marketCap(b.value).compareTo(_marketCap(a.value)));
    return [
      _heading('India Market Pulse',
          '${_period.title} vs ${_period.prior} • matched company aggregates'),
      _panel(
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('COVERED UNIVERSE',
                style: TextStyle(
                    color: Color(0xFFB6C8F5),
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                    letterSpacing: 1)),
            const SizedBox(height: 7),
            Text('${_whole.format(a.count)} listed companies',
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 24)),
            const SizedBox(height: 5),
            Text('$sectorCount sectors  •  $industryCount basic industries',
                style: const TextStyle(color: Color(0xFFDCE5FA), fontSize: 13))
          ]),
          color: _navy),
      _pair(
          _metric('Revenue growth YoY', _pct(a.salesGrowth),
              note: '${a.salesCount} matched', color: _tone(a.salesGrowth)),
          _metric('PAT growth YoY', _pct(a.profitGrowth),
              note: '${a.profitCount} matched', color: _tone(a.profitGrowth))),
      _pair(
          _metric('PAT margin', _pct(a.patMargin, signed: false),
              note: 'Prior: ${_pct(a.priorMargin, signed: false)}'),
          _metric('Margin change', _bps(a.marginBps),
              note: '${a.marginCount} matched', color: _tone(a.marginBps))),
      _pair(
          _metric('Revenue (₹ Cr)', a.salesCount == 0 ? '—' : _amount(a.sales)),
          _metric('PAT (₹ Cr)', a.profitCount == 0 ? '—' : _amount(a.profit))),
      _heading('Earnings breadth',
          'Share of comparable companies reporting an improvement'),
      _breadth('Revenue growth', a.revenueBreadth, a.salesBreadthCount),
      _breadth('PAT improvement', a.profitBreadth, a.profitCount),
      _heading('Sector earnings map',
          'Equal-size sector tiles, ordered by market cap. Colour indicates aggregate PAT growth; tap to explore companies.'),
      LayoutBuilder(builder: (context, constraints) {
        final width = (constraints.maxWidth - 8) / 2;
        return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: entries.map((e) {
              final ag = EarningsAggregate(e.value, _period);
              final tone = _tone(ag.profitGrowth);
              return SizedBox(
                  width: width,
                  child: Material(
                      color: tone.withAlpha(22),
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _open(3, sector: e.key),
                          child: Padding(
                              padding: const EdgeInsets.all(11),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(e.key,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                            color: _ink)),
                                    const SizedBox(height: 5),
                                    Text(_pct(ag.profitGrowth),
                                        style: TextStyle(
                                            color: tone,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 17)),
                                    Text('${ag.count} companies',
                                        style: const TextStyle(
                                            color: _muted, fontSize: 10))
                                  ])))));
            }).toList());
      }),
      const SizedBox(height: 18),
      _heading('Profit concentration',
          'Aggregate PAT growth excluding up to five largest positive PAT contributors.'),
      _pair(
          _metric('All companies', _pct(a.profitGrowth),
              color: _tone(a.profitGrowth)),
          _metric('Excluding top ${top.length}', _pct(ex.profitGrowth),
              color: _tone(ex.profitGrowth))),
      ...top.map((c) => _panel(Row(children: [
            Expanded(
                child: Text(label(c, 's'),
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            Text('+₹${_amount(number(c[k[2]])! - number(c[k[3]])!)} Cr',
                style: const TextStyle(
                    color: _positive, fontWeight: FontWeight.w700))
          ]))),
    ];
  }

  double _marketCap(Iterable<Q2Row> rows) =>
      rows.fold<double>(0, (s, c) => s + (number(c['mc']) ?? 0));
  Map<String, List<Q2Row>> _group(List<Q2Row> rows, String key) {
    final out = <String, List<Q2Row>>{};
    for (final c in rows) {
      out.putIfAbsent(label(c, key), () => <Q2Row>[]).add(c);
    }
    return out;
  }

  Widget _groupCard(String title, List<Q2Row> rows, VoidCallback tap) {
    final a = EarningsAggregate(rows, _period);
    return _panel(InkWell(
        onTap: tap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800))),
            const Icon(Icons.chevron_right, color: _muted)
          ]),
          Text('${rows.length} companies',
              style: const TextStyle(color: _muted, fontSize: 11)),
          const SizedBox(height: 12),
          _miniMetrics(a)
        ])));
  }

  Widget _miniMetrics(EarningsAggregate a) =>
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
            child:
                _small('Sales YoY', _pct(a.salesGrowth), _tone(a.salesGrowth))),
        Expanded(
            child:
                _small('PAT YoY', _pct(a.profitGrowth), _tone(a.profitGrowth))),
        Expanded(
            child: _small('Margin Δ', _bps(a.marginBps), _tone(a.marginBps)))
      ]);
  Widget _small(String name, String value, Color color) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(name, style: const TextStyle(color: _muted, fontSize: 10)),
        const SizedBox(height: 4),
        Text(value,
            style: TextStyle(
                color: color, fontWeight: FontWeight.w800, fontSize: 13))
      ]);
  Widget _searchField(String hint) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
          controller: _searchController,
          onChanged: (v) => setState(() {
                _search = v.toLowerCase().trim();
                _shown = 25;
              }),
          decoration: InputDecoration(
              hintText: hint,
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _line)),
              contentPadding: const EdgeInsets.all(12))));
  List<Widget> _groups(Q2Data d, String key) {
    final groups = _group(d.companies, key);
    final entries = groups.entries
        .where((e) => e.key.toLowerCase().contains(_search))
        .toList()
      ..sort((a, b) => _marketCap(b.value).compareTo(_marketCap(a.value)));
    return [
      _heading(key == 'sec' ? 'Macro-economic sectors' : 'Basic industries',
          '${_period.title} • sorted by covered market capitalisation'),
      _searchField('Search ${key == 'sec' ? 'sectors' : 'industries'}'),
      if (entries.isEmpty) const Text('No matching groups.'),
      ...entries.take(_shown).map((e) => _groupCard(
          e.key,
          e.value,
          () => key == 'sec'
              ? _open(3, sector: e.key)
              : _open(3, industry: e.key))),
      if (entries.length > _shown)
        OutlinedButton(
            onPressed: () => setState(() => _shown += 25),
            child: Text('Show more (${entries.length - _shown} remaining)'))
    ];
  }

  Widget _drop(String title, String value, List<String> choices,
          ValueChanged<String> onChanged) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: DropdownButtonFormField<String>(
              key: ValueKey('$title-$value'),
              isExpanded: true,
              initialValue: choices.contains(value) ? value : choices.first,
              decoration: InputDecoration(
                  labelText: title,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
              items: choices
                  .map((s) => DropdownMenuItem(
                      value: s,
                      child: Text(s.isEmpty ? 'All' : s,
                          overflow: TextOverflow.ellipsis)))
                  .toList(),
              onChanged: (v) {
                if (v != null) onChanged(v);
              }));
  String _basketName(Q2Data d) {
    for (final b in d.baskets) {
      if (b['id'] == _basket) return label(b, 'name');
    }
    return _basket;
  }

  List<Widget> _companies(Q2Data d) {
    final sectors = d.companies.map((c) => label(c, 'sec')).toSet().toList()
      ..sort();
    final industries = d.companies
        .where((c) => _sector.isEmpty || label(c, 'sec') == _sector)
        .map((c) => label(c, 'ind'))
        .toSet()
        .toList()
      ..sort();
    final k = _period.keys;
    double? metric(Q2Row c) {
      switch (_sort) {
        case 'Sales growth':
          return growth(number(c[k[0]]), number(c[k[1]]));
        case 'PAT growth':
          final p = number(c[k[2]]), pp = number(c[k[3]]);
          return patState(p, pp) == null ? growth(p, pp) : null;
        case 'PAT margin':
          return margin(number(c[k[2]]), number(c[k[0]]));
        default:
          return number(c['mc']);
      }
    }

    final list = d.companies
        .where((c) =>
            (_sector.isEmpty || label(c, 'sec') == _sector) &&
            (_industry.isEmpty || label(c, 'ind') == _industry) &&
            (_basket.isEmpty ||
                (c['bk'] is List && (c['bk'] as List).contains(_basket))) &&
            '${label(c, 'n')} ${label(c, 's')} ${label(c, 'b')}'
                .toLowerCase()
                .contains(_search))
        .toList()
      ..sort((a, b) {
        final x = metric(a), y = metric(b);
        if (x == null) return y == null ? 0 : 1;
        if (y == null) return -1;
        return y.compareTo(x);
      });
    return [
      _heading('Company explorer',
          'Search NSE symbols, BSE codes or company names.'),
      _searchField('Search companies'),
      _drop(
          'Sector',
          _sector,
          ['', ...sectors],
          (v) => setState(() {
                _sector = v;
                _industry = '';
                _shown = 25;
              })),
      _drop(
          'Industry',
          _industry,
          ['', ...industries],
          (v) => setState(() {
                _industry = v;
                _shown = 25;
              })),
      _drop(
          'Sort by',
          _sort,
          ['Market cap', 'Sales growth', 'PAT growth', 'PAT margin'],
          (v) => setState(() {
                _sort = v;
                _shown = 25;
              })),
      if (_basket.isNotEmpty)
        Align(
            alignment: Alignment.centerLeft,
            child: InputChip(
                label: Text('Basket: ${_basketName(d)}'),
                onDeleted: () => setState(() {
                      _basket = '';
                      _shown = 25;
                    }))),
      Text('${_whole.format(list.length)} matching companies',
          style: const TextStyle(color: _muted, fontSize: 12)),
      const SizedBox(height: 8),
      if (list.isEmpty) const Text('No matching companies.'),
      ...list.take(_shown).map((c) => _companyCard(c)),
      if (list.length > _shown)
        OutlinedButton(
            onPressed: () => setState(() => _shown += 25),
            child: Text('Show more (${list.length - _shown} remaining)'))
    ];
  }

  Widget _companyCard(Q2Row c) {
    final k = _period.keys;
    final s = number(c[k[0]]),
        sp = number(c[k[1]]),
        p = number(c[k[2]]),
        pp = number(c[k[3]]);
    final sg = growth(s, sp),
        pg = patState(p, pp) == null ? growth(p, pp) : null;
    return _panel(InkWell(
        onTap: () => _detail(c),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(label(c, 'n'),
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 15))),
            const Icon(Icons.chevron_right, color: _muted)
          ]),
          Text('${label(c, 's')} • ${label(c, 'ind')}',
              style: const TextStyle(color: _muted, fontSize: 11)),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _small('Sales YoY', _pct(sg), _tone(sg))),
            Expanded(
                child:
                    _small('PAT YoY', patState(p, pp) ?? _pct(pg), _tone(pg))),
            Expanded(
                child: _small(
                    'PAT margin', _pct(margin(p, s), signed: false), _ink))
          ])
        ])));
  }

  void _detail(Q2Row c) {
    final k = _period.keys;
    final p = number(c[k[2]]), pp = number(c[k[3]]);
    showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: _bg,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (ctx) => SafeArea(
            child: FractionallySizedBox(
                heightFactor: .9,
                child: ListView(padding: const EdgeInsets.all(18), children: [
                  Row(children: [
                    Expanded(
                        child: _heading(label(c, 'n'),
                            '${label(c, 's')} • ${label(c, 'sec')} • ${label(c, 'ind')}')),
                    IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close))
                  ]),
                  _heading('${_period.title} scorecard',
                      'Current and comparable prior period • ₹ crore'),
                  _panel(Column(children: [
                    _kv('Revenue', _amount(number(c[k[0]]))),
                    _kv('Prior revenue', _amount(number(c[k[1]]))),
                    _kv('PAT', _amount(p)),
                    _kv('Prior PAT', _amount(pp)),
                    _kv('PAT YoY', patState(p, pp) ?? _pct(growth(p, pp))),
                    _kv('PAT margin',
                        _pct(margin(p, number(c[k[0]])), signed: false))
                  ])),
                  _heading('Balance sheet', '30 Sep 2026 snapshot • ₹ crore'),
                  _panel(Column(children: [
                    for (final item in const {
                      'mc': 'Market cap (source snapshot)',
                      'nw': 'Net worth',
                      'debt': 'Debt',
                      'cash': 'Cash',
                      'nd': 'Net debt',
                      'ppe': 'Fixed assets',
                      'cwip': 'Capital WIP',
                      'nwc': 'Working capital'
                    }.entries)
                      _kv(item.value, _amount(number(c[item.key])))
                  ])),
                  _heading('Cash flow', 'H1 FY27 • ₹ crore'),
                  _panel(Column(children: [
                    for (final item in const {
                      'cfo': 'Operating cash flow',
                      'capex': 'CapEx',
                      'fcf': 'Free cash flow',
                      'cfi': 'Investing cash flow',
                      'cff': 'Financing cash flow'
                    }.entries)
                      _kv(item.value, _amount(number(c[item.key]))),
                    if (c['fin'] == true || c['fin'] == 1)
                      const Text(
                          'Financial services: cash-flow and leverage metrics are not directly comparable with non-financial companies.',
                          style: TextStyle(color: _muted, fontSize: 11))
                  ])),
                  if (c['dq'] != null)
                    _panel(Text('Source data notes: ${c['dq']}',
                        style: const TextStyle(color: _muted, fontSize: 12)))
                ]))));
  }

  Widget _kv(String key, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
            child:
                Text(key, style: const TextStyle(color: _muted, fontSize: 12))),
        const SizedBox(width: 10),
        Flexible(
            child: Text(value,
                textAlign: TextAlign.end,
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)))
      ]));
  List<Widget> _baskets(Q2Data d) => [
        _heading('PFI thematic baskets',
            'Constituent fundamentals, not basket investment returns.'),
        ...d.baskets.map((b) {
          final members = b['members'] is List
              ? (b['members'] as List).toSet()
              : <dynamic>{};
          final rows =
              d.companies.where((c) => members.contains(c['s'])).toList();
          return _groupCard(
              label(b, 'name'), rows, () => _open(3, basket: label(b, 'id')));
        })
      ];
  List<Widget> _indices(Q2Data d) => [
        _heading('Broader indices',
            'Official workbook P&L aggregates only. Company-level index membership is not supplied.'),
        if (_period == EarningsPeriod.q1)
          const Text('Q1 index aggregates are not supplied. Choose Q2 or H1.')
        else
          ...d.indices.map((i) {
            final a = EarningsAggregate([i], _period);
            return _panel(
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label(i, 'name').replaceAll('_', ' '),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 12),
              _miniMetrics(a),
              const SizedBox(height: 8),
              _kv('Revenue (₹ Cr)', _amount(number(i[_period.keys[0]]))),
              _kv('PAT (₹ Cr)', _amount(number(i[_period.keys[2]])))
            ]));
          })
      ];
  List<Widget> _trends(Q2Data d) {
    final periods =
        d.trend['periods'] is List ? d.trend['periods'] as List : [];
    final series = record(d.trend['series']);
    return [
      _heading('Historical earnings trends',
          '${label(d.trend, 'universe')} • workbook observations across distinct reporting periods.'),
      for (int i = 0; i < periods.length; i++)
        _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(periods[i].toString().replaceAll('_', ' '),
              style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          for (final e in series.entries)
            if (e.value is List && i < (e.value as List).length)
              _kv(
                  e.key,
                  e.key == 'PE'
                      ? _amount(number((e.value as List)[i]))
                      : _pct(number((e.value as List)[i])))
        ])),
      _panel(const Text(
          'Annual, quarterly, half-year and nine-month observations are shown separately because they are not a continuous like-for-like time series.',
          style: TextStyle(color: _muted, fontSize: 12)))
    ];
  }

  List<Widget> _notes(Q2Data d) => [
        _heading('Data & methodology',
            'Coverage, reporting basis and source reconciliation.'),
        _panel(Text(label(d.meta, 'periodNote'),
            style: const TextStyle(fontSize: 12, height: 1.5))),
        _panel(const Text(
            'Aggregate growth uses matched current/prior records. Margins use records with both sales and PAT in both periods. Missing values are not treated as zero. Company PAT growth is not shown for loss or zero-base transitions. Amounts are in ₹ crore.',
            style: TextStyle(fontSize: 12, height: 1.5))),
        _heading(
            'Data quality checks', 'Reported by the source workbook audit.'),
        ...records(d.audit['checks']).map((r) =>
            _panel(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(
                  r['passed'] == true
                      ? Icons.check_circle_outline
                      : Icons.info_outline,
                  color: r['passed'] == true ? _positive : _muted,
                  size: 18),
              const SizedBox(width: 8),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(label(r, 'name'),
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12)),
                    const SizedBox(height: 4),
                    Text(label(r, 'detail'),
                        style: const TextStyle(color: _muted, fontSize: 11))
                  ]))
            ])))
      ];
}
   