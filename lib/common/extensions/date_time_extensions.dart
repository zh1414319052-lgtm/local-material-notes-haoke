// ignore_for_file: non_constant_identifier_names

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'build_context_extension.dart';

/// Extends the [DateTime] class with some utilities functions.
extension DateTimeExtensions on DateTime {
  /// Returns the date and time formatted to use in a file's name.
  ///
  /// Pattern: `dd-MM-yyyy_HH-mm-ss`.
  String get filename => DateFormat('dd-MM-yyyy_HH-mm-ss').format(this);

  /// Returns the date and time formatted to use in a log file.
  ///
  /// Pattern: `dd/MM/yyyy - HH:mm:ss`.
  String get log => DateFormat('dd/MM/yyyy - HH:mm:ss').format(this);

  /// Returns the date and time formatted in a readable manner, according to the current locale.
  ///
  /// Pattern: `{date} at {time}`.
  String yMMMMd_at_Hm(BuildContext context) {
    final localeName = context.l.localeName;

    final date = DateFormat.yMMMMd(localeName).format(this);
    final time = DateFormat.Hm(localeName).format(this);

    return '$date ${context.l.about_time_at} $time';
  }

  /// Returns a compact, localized date label for note tiles (e.g. `Today 14:30`, `Yesterday 09:15`, or `Dec 20`).
  String compactTileDate(BuildContext context) {
    final localeName = context.l.localeName;
    final now = DateTime.now();
    final local = toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final dateOnly = DateTime(local.year, local.month, local.day);
    final dayDiff = today.difference(dateOnly).inDays;

    if (dayDiff == 0) {
      return context.l.date_today_at(DateFormat.Hm(localeName).format(local));
    }
    if (dayDiff == 1) {
      return context.l.date_yesterday_at(DateFormat.Hm(localeName).format(local));
    }
    if (local.year == now.year) {
      return DateFormat.MMMd(localeName).format(local);
    }

    return DateFormat.yMMMd(localeName).format(local);
  }
}
