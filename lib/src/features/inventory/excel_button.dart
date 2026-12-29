import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/net/api_client.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/excel.dart';
import '../../widgets/select.dart';

/// Excel on an inventory list or document, the web admin's button on a phone:
/// pick a column layout, get the file, hand it to whatever the operator sends
/// files with.
///
/// [request] is read when tapped, not when built, so a list passes the filters
/// it is showing at that moment — the same rule the web admin's button
/// follows.
class InventoryExcelButton extends ConsumerStatefulWidget {
  const InventoryExcelButton({
    super.key,
    required this.entity,
    required this.request,
    this.dense = false,
  });

  final InventoryExcel entity;

  /// The document (`documentId`) or the list's current filters.
  final Map<String, dynamic> Function() request;

  /// Inside a row rather than in the app bar: a small text button.
  final bool dense;

  @override
  ConsumerState<InventoryExcelButton> createState() =>
      _InventoryExcelButtonState();
}

class _InventoryExcelButtonState extends ConsumerState<InventoryExcelButton> {
  bool _busy = false;

  Future<void> _run() async {
    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);
    final lang = Localizations.localeOf(context).languageCode == 'en'
        ? 'en'
        : 'ka';
    final repo = ref.read(inventoryRepositoryProvider);

    setState(() => _busy = true);
    try {
      final templates = await repo.excelTemplates(widget.entity, lang);

      if (templates.isEmpty) {
        messenger.showSnackBar(SnackBar(content: Text(l.serverProblem)));

        return;
      }

      final template = templates.length == 1
          ? templates.single
          : await _pick(templates, l);

      if (template == null) return;

      var outcome = await repo.exportExcel(widget.entity, {
        ...widget.request(),
        'templateId': template.id,
        'language': template.builtIn ? lang : null,
      });

      if (outcome case ExcelJobStarted(:final job)) {
        messenger.showSnackBar(SnackBar(content: Text(l.excelPreparing)));
        outcome = await _waitFor(job, repo, l);
      }

      if (outcome case ExcelFile file) await shareExcel(file);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<ExcelTemplate?> _pick(List<ExcelTemplate> templates, L l) async {
    final picked = await showSelectSheet<ExcelTemplate>(
      context,
      title: l.excelPickTemplate,
      hasSelection: false,
      options: [
        for (final template in templates)
          SelectOption(
            value: template,
            label: template.name,
            icon: LucideIcons.file_spreadsheet,
          ),
      ],
    );

    return picked?.value;
  }

  /// A queued file, followed until it exists.
  ///
  /// ponytail: a 2-second poll with a two-minute ceiling. A phone has no job
  /// tray to park this in the way the web admin does, so the operator waits
  /// with it; if exports ever outgrow two minutes this wants the tray, not a
  /// longer wait.
  Future<ExcelOutcome> _waitFor(
    ExcelJob job,
    InventoryRepository repo,
    L l,
  ) async {
    for (var tick = 0; tick < 60; tick++) {
      await Future<void>.delayed(const Duration(seconds: 2));

      final now = await repo.excelJob(job.id);

      if (now.isDone) return repo.excelJobFile(now);
      if (now.isFailed) {
        throw ApiException(0, now.message ?? l.serverProblem);
      }
    }

    throw ApiException(0, l.serverProblem);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final icon = _busy
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(LucideIcons.file_spreadsheet, size: widget.dense ? 18 : null);

    void tap() {
      HapticFeedback.lightImpact();
      _run();
    }

    if (widget.dense) {
      return TextButton.icon(
        onPressed: _busy ? null : tap,
        icon: icon,
        label: Text(l.excelExport),
      );
    }

    return IconButton(
      tooltip: l.excelExport,
      onPressed: _busy ? null : tap,
      icon: icon,
    );
  }
}

/// Hands the file to whatever the operator sends files with.
Future<void> shareExcel(ExcelFile excel) async {
  final path = '${(await getTemporaryDirectory()).path}/${excel.fileName}';

  await File(path).writeAsBytes(excel.bytes, flush: true);

  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile(
          path,
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        ),
      ],
      fileNameOverrides: [excel.fileName],
    ),
  );
}
