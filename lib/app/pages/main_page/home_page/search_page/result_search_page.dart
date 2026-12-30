import 'package:flutter/material.dart';
import 'suggested_search_page.dart';

class ResultSearchPage extends StatelessWidget {
  static const String pageName = '/result-search-page';
  const ResultSearchPage({super.key});

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    return SuggestedSearchPage(initialQuery: args is String ? args : '');
  }
}
