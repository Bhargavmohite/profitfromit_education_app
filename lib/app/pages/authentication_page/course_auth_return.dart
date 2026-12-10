import 'package:flutter/material.dart';
import 'package:webinar/app/pages/main_page/main_page.dart';
import 'package:webinar/app/pages/main_page/home_page/single_course_page/single_course_page.dart';

// Only carry the selected public course ID and bundle flag through auth.
List<dynamic>? courseAuthReturn(BuildContext context) {
  final args = ModalRoute.of(context)?.settings.arguments;
  if (args is List && args.length == 2 && args[0] is int && args[1] is bool) {
    return List<dynamic>.of(args);
  }
  return null;
}

void openAfterCourseAuth(BuildContext context) {
  final course = courseAuthReturn(context);
  final navigator = Navigator.of(context);
  navigator.pushNamedAndRemoveUntil(MainPage.pageName, (route) => false);
  if (course != null) {
    navigator.pushNamed(SingleCoursePage.pageName, arguments: course);
  }
}
