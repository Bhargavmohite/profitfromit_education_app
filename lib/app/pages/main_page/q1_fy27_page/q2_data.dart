import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:webinar/common/utils/constants.dart';

typedef Q2Row = Map<String, dynamic>;

Q2Row record(dynamic value) => value is Map
    ? Map<String, dynamic>.from(value) : <String, dynamic>{};
List<Q2Row> records(dynamic value) => value is List
    ? value.whereType<Map>().map(record).toList() : <Q2Row>[];
double? number(dynamic value) => value is num && value.isFinite
    ? value.toDouble() : null;
String label(Q2Row row, String key) => row[key]?.toString() ?? '—';

enum EarningsPeriod { q2, h1, q1 }
extension PeriodFields on EarningsPeriod {
  String get title => ['Q2 FY27', 'H1 FY27', 'Q1 FY27'][index];
  String get prior => ['Q2 FY26', 'H1 FY26', 'Q1 FY26'][index];
  List<String> get keys => const [
    ['qs','qsp','qp','qpp'], ['hs','hsp','hp','hpp'],
    ['q1s','q1sp','q1p','q1pp']
  ][index];
}

double? growth(double? current, double? previous) =>
    current != null && previous != null && previous > 0
        ? current / previous - 1 : null;
double? margin(double? profit, double? sales) =>
    profit != null && sales != null && sales > 0 ? profit / sales : null;
String? patState(double? current, double? previous) {
  if (current == null || previous == null) return null;
  if (previous > 0 && current > 0) return null;
  if (previous > 0) return 'Profit → Loss';
  if (current > 0) return 'Loss → Profit';
  if (previous < 0 && current < 0) {
    if (current > previous) return 'Loss narrowed';
    if (current < previous) return 'Loss widened';
  }
  return 'n.m.';
}

class EarningsAggregate {
  EarningsAggregate(Iterable<Q2Row> input, EarningsPeriod period) {
    final k = period.keys;
    for (final c in input) {
      count++;
      final s = number(c[k[0]]), sp = number(c[k[1]]);
      final p = number(c[k[2]]), pp = number(c[k[3]]);
      if (s != null && sp != null) {
        sales += s; priorSales += sp; salesCount++;
        if (sp > 0) { salesBreadthCount++; if (s > sp) salesUp++; }
      }
      if (p != null && pp != null) {
        profit += p; priorProfit += pp; profitCount++;
        if (p > pp) profitUp++;
      }
      if (s != null && sp != null && p != null && pp != null) {
        matchedSales += s; matchedPriorSales += sp;
        matchedProfit += p; matchedPriorProfit += pp; marginCount++;
      }
    }
  }
  int count=0, salesCount=0, profitCount=0, marginCount=0;
  int salesUp=0, salesBreadthCount=0, profitUp=0;
  double sales=0, priorSales=0, profit=0, priorProfit=0;
  double matchedSales=0, matchedPriorSales=0, matchedProfit=0, matchedPriorProfit=0;
  double? get salesGrowth => growth(sales, priorSales);
  double? get profitGrowth => growth(profit, priorProfit);
  double? get patMargin => margin(matchedProfit, matchedSales);
  double? get priorMargin => margin(matchedPriorProfit, matchedPriorSales);
  double? get marginBps => patMargin != null && priorMargin != null
      ? (patMargin! - priorMargin!) * 10000 : null;
  double? get revenueBreadth => salesBreadthCount > 0 ? salesUp / salesBreadthCount : null;
  double? get profitBreadth => profitCount > 0 ? profitUp / profitCount : null;
}

class Q2Data {
  Q2Data(Q2Row root)
      : meta=record(root['meta']), companies=records(root['companies']),
        baskets=records(root['baskets']), indices=records(root['indices']),
        trend=record(root['trend']), audit=record(root['audit']) {
    if (meta['edition'] != 'Q2 & H1 FY27' || companies.isEmpty ||
        !['baskets','indices','trend','audit'].every(root.containsKey)) {
      throw const FormatException('Unexpected or incomplete Q2 FY27 dataset.');
    }
  }
  final Q2Row meta, trend, audit;
  final List<Q2Row> companies, baskets, indices;
  String get source => label(meta, 'source');
}

Q2Data decodeQ2(String body) {
  final root=record(jsonDecode(body));
  if (root['success'] != true) throw const FormatException('Quarterly data unavailable.');
  return Q2Data(record(root['data']));
}

Future<Q2Data> loadQ2() async {
  final response = await http.get(
    Uri.parse('${Constants.baseUrl}q2-fy27/dashboard'),
    headers: {'Accept':'application/json','Cache-Control':'no-cache'},
  ).timeout(const Duration(seconds: 40));
  if (response.statusCode != 200) {
    throw Exception('Dashboard API returned HTTP ${response.statusCode}.');
  }
  return compute(decodeQ2, utf8.decode(response.bodyBytes));
}
