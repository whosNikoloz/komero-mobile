import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/src/models/excel.dart';

/// The inventory Excel answer: a job while a big list is prepared, bytes with
/// a name once it exists. The name is the part worth a test — a Georgian file
/// name arrives percent-encoded and the plain `filename=` beside it is
/// mangled, so taking the wrong one ships unreadable files.
void main() {
  group('excelFileName', () {
    test('takes the plain name', () {
      expect(
        excelFileName('attachment; filename="stock.xlsx"', 'stock.xlsx'),
        'stock.xlsx',
      );
    });

    test('prefers the encoded name over the mangled plain one', () {
      const header =
          "attachment; filename=\"______.xlsx\"; "
          "filename*=UTF-8''%E1%83%9B%E1%83%90%E1%83%A0%E1%83%90%E1%83%92%E1%83%98.xlsx";

      expect(excelFileName(header, 'stock.xlsx'), 'მარაგი.xlsx');
    });

    test('falls back when the header is missing or says nothing', () {
      expect(excelFileName(null, 'counts.xlsx'), 'counts.xlsx');
      expect(excelFileName('attachment', 'counts.xlsx'), 'counts.xlsx');
    });

    test('falls back to the plain name when the encoding is broken', () {
      expect(
        excelFileName(
          "attachment; filename=\"stock.xlsx\"; filename*=UTF-8''%E1%zz.xlsx",
          'fallback.xlsx',
        ),
        'stock.xlsx',
      );
    });
  });

  test('a queued export parses as a job, not a file', () {
    final job = ExcelJob.fromJson({
      'id': 'j1',
      'status': 'Running',
      'fileName': 'movements.xlsx',
      'percentComplete': 40,
    });

    expect(job.isDone, isFalse);
    expect(job.isFailed, isFalse);
    expect(job.percentComplete, 40);
    expect(ExcelJob.fromJson({'id': 'j1', 'status': 'Completed'}).isDone, isTrue);
  });

  test('a built-in template is the one that follows the reader language', () {
    final builtIn = ExcelTemplate.fromJson({
      'id': 'builtin:stock:default',
      'name': 'Stock',
      'builtIn': true,
      'language': 'en',
    });
    final saved = ExcelTemplate.fromJson({'id': 't1', 'name': 'Mine'});

    expect(builtIn.builtIn, isTrue);
    expect(saved.builtIn, isFalse);
    expect(saved.name, 'Mine');
  });
}
