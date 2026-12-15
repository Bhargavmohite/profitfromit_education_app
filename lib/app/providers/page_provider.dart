// ignore_for_file: unused_import

import 'package:flutter/material.dart';
import 'package:webinar/app/services/app_activity/app_activity_service.dart';
import 'package:webinar/app/pages/main_page/categories_page/categories_page.dart';
import 'package:webinar/app/pages/main_page/home_page/events_page/events_page.dart';
import 'package:webinar/app/pages/main_page/home_page/home_page.dart';
import 'package:webinar/common/enums/page_name_enum.dart';

import '../pages/main_page/blog_page/blogs_page.dart';
import '../pages/main_page/classes_page/classes_page.dart';
import '../pages/main_page/providers_page/providers_page.dart';

class PageProvider extends ChangeNotifier {
  PageNames page = PageNames.home;

  Map<PageNames, Widget> pages = {
    PageNames.home: const HomePage(),
    PageNames.categories: const CategoriesPage(),
    // added latest event menu and remove provider on 06-05-2026
    PageNames.latestEvents: const EventsPage(),
    // PageNames.providers: const ProvidersPage(),
    PageNames.blog: const BlogsPage(),
    PageNames.myClasses: const ClassesPage(),
  };

  setPage(PageNames data, {bool emit = true}) {
    page = data;
    AppActivityService.instance.mainTabChanged(data.name);
    if (emit) {
      notifyListeners();
    }
  }
}
