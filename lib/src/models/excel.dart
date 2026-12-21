import 'dart:typed_data';

/// The inventory lists and documents an Excel file can be made of
/// (`POST api/admin/inventory-excel/{entity}`). Export only — the phone never
/// imports a sheet, and the web admin's import flows stay there.
enum InventoryExcel { stock, movements, transfers, counts }

/// A column layout for one list: the built-in ones the backend ships, plus
/// whatever the merchant saved in the web admin.
class ExcelTemplate {
  ExcelTemplate({
    required this.id,
    required this.name,
    required this.builtIn,
    required this.language,
  });

  factory ExcelTemplate.fromJson(Map<String, dynamic> j) => ExcelTemplate(
    id: '${j['id']}',
    name: '${j['name'] ?? ''}',
    builtIn: j['builtIn'] == true,
    language: j['language'] as String?,
  );

  final String id;
  final String name;

  /// A built-in template follows the reader's language; a saved one keeps the
  /// language it was saved in.
  final bool builtIn;
  final String? language;
}

/// A file the server is preparing in the background, because the list was too
/// big to answer with at once (`api/admin/excel-jobs`).
class ExcelJob {
  ExcelJob({
    required this.id,
    required this.status,
    required this.fileName,
    required this.percentComplete,
    this.message,
  });

  factory ExcelJob.fromJson(Map<String, dynamic> j) => ExcelJob(
    id: '${j['id']}',
    status: '${j['status']}',
    fileName: '${j['fileName'] ?? 'export.xlsx'}',
    percentComplete: (j['percentComplete'] as num?)?.toInt() ?? 0,
    message: j['message'] as String?,
  );

  final String id;

  /// `Queued` · `Running` · `Completed` · `Failed`.
  final String status;
  final String fileName;
  final int percentComplete;
  final String? message;

  bool get isDone => status == 'Completed';
  bool get isFailed => status == 'Failed';
}

/// What asking for an Excel file gets you: the file, or the job making it.
sealed class ExcelOutcome {
  const ExcelOutcome();
}

class ExcelFile extends ExcelOutcome {
  const ExcelFile(this.bytes, this.fileName);

  final Uint8List bytes;
  final String fileName;
}

class ExcelJobStarted extends ExcelOutcome {
  const ExcelJobStarted(this.job);

  final ExcelJob job;
}

/// The file's own name out of `Content-Disposition`, or [fallback].
///
/// A Georgian name arrives RFC 5987-encoded (`filename*=UTF-8''...`) and the
/// plain `filename="..."` beside it is then mangled, so the starred form wins.
String excelFileName(String? header, String fallback) {
  if (header == null) return fallback;

  final star = RegExp(
    r"filename\*=UTF-8''([^;]+)",
    caseSensitive: false,
  ).firstMatch(header);

  if (star != null) {
    try {
      return Uri.decodeComponent(star.group(1)!);
    } catch (_) {
      /* a name that is not valid percent-encoding: use the plain one */
    }
  }

  return RegExp(
        'filename="?([^";]+)"?',
        caseSensitive: false,
      ).firstMatch(header)?.group(1) ??
      fallback;
}
