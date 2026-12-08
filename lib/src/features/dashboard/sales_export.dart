import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../l10n_ext.dart';
import '../../models/stats.dart';
import 'stats_range.dart';

/// The period on screen, as a file an accountant can open.
///
/// Every figure here is already drawn on Home — the point is getting it off
/// the phone. A merchant's bookkeeper wants a column of dates and a column of
/// takings, monthly, and the alternative to this is the merchant reading
/// numbers down a phone line.
///
/// CSV written by hand rather than with a package: it is a join and an escape
/// rule, and both are below.
Future<void> shareSalesCsv({
  required BuildContext context,
  required DashboardStats stats,
  required StatsRange range,
  required String storeName,
}) async {
  final l = context.l;
  final day = DateFormat('yyyy-MM-dd');
  final document = salesCsvDocument(context: context, stats: stats);

  final name =
      'komero-${_slug(storeName)}-'
      '${day.format(range.from)}_${day.format(range.to)}.csv';

  final file = File('${(await getTemporaryDirectory()).path}/$name');

  await file.writeAsString(document, flush: true);

  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'text/csv')],
      fileNameOverrides: [name],
      subject: '${l.salesReport} · $storeName',
    ),
  );
}

/// The file's text: a header, a line per day, a gap, and the period's totals.
///
/// A day with no sales is a row of zeroes rather than a missing row — a gap
/// in the dates reads as missing data, not as a quiet Sunday.
String buildSalesCsv({
  required BuildContext context,
  required DashboardStats stats,
}) {
  final l = context.l;
  final day = DateFormat('yyyy-MM-dd');

  final rows = <List<String>>[
    [l.date, l.revenue, l.orders],
    for (final point in stats.salesOverTime)
      [
        day.format(point.date.toLocal()),
        point.revenue.toString(),
        point.orderCount.toString(),
      ],
    // The totals the period adds up to, after a blank line: the two numbers
    // anyone opening this wants, without having to sum a column themselves.
    const ['', '', ''],
    [l.total, stats.periodRevenue.toString(), stats.periodOrders.toString()],
  ];

  return rows.map((row) => row.map(escapeCsvField).join(',')).join('\r\n');
}

/// The rows behind a byte-order mark.
///
/// Excel on a Georgian or Russian desktop reads a UTF-8 file without one as
/// mojibake, and a report of unreadable product names is not a report.
String salesCsvDocument({
  required BuildContext context,
  required DashboardStats stats,
}) => '﻿${buildSalesCsv(context: context, stats: stats)}';

/// RFC 4180: a field holding a comma, a quote or a newline is wrapped in
/// quotes, and quotes inside it are doubled. Without this a store called
/// `Bazari, Tbilisi` quietly becomes two columns.
String escapeCsvField(String value) {
  if (!value.contains(RegExp('[",\r\n]'))) return value;

  return '"${value.replaceAll('"', '""')}"';
}

/// A file name that survives every OS it might be shared into.
String _slug(String value) {
  final slug = value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');

  return slug.isEmpty ? 'store' : slug;
}
