import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/admin_repositories.dart';
import '../../l10n_ext.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/common.dart';
import '../../widgets/sheet.dart';
import '../auth/access.dart';
import '../../models/perm.dart';
import '../../widgets/press.dart';

// ─── FAQ ─────────────────────────────────────────────────────────────────────

final faqsProvider = FutureProvider<List<Faq>>(
  (ref) => ref.watch(faqRepositoryProvider).list(),
);

class FaqsScreen extends ConsumerWidget {
  const FaqsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.c;
    final faqs = ref.watch(faqsProvider);

    return AppScaffold(
      title: l.faqs,
      actions: [
        if (ref.allowed(Perm.faqsCreate))
        IconButton(
          tooltip: l.addNew,
          onPressed: () => _edit(context, ref),
          icon: const Icon(LucideIcons.plus),
        ),
        const SizedBox(width: 4),
      ],
      body: PullRefresh(
        onRefresh: () async {
          ref.invalidate(faqsProvider);
          await ref.read(faqsProvider.future);
        },
        child: AsyncView(
          value: faqs,
          loading: const SkeletonList(rows: 6),
          onRetry: () => ref.invalidate(faqsProvider),
          data: (items) {
            if (items.isEmpty) {
              return EmptyState(message: l.noResults, icon: LucideIcons.circle_question_mark);
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
              itemCount: items.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, indent: 20, color: c.border),
              itemBuilder: (_, i) {
                final faq = items[i];

                return ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(20, 6, 8, 6),
                  title: Text(
                    faq.question,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: c.text,
                    ),
                  ),
                  subtitle: Text(
                    faq.answer,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: c.textMuted),
                  ),
                  trailing: !ref.allowed(Perm.faqsDelete)
                      ? null
                      : IconButton(
                    tooltip: l.delete,
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);

                      try {
                        await ref.read(faqRepositoryProvider).delete(faq.id);
                        ref.invalidate(faqsProvider);
                      } catch (e) {
                        messenger.showSnackBar(SnackBar(content: Text('$e')));
                      }
                    },
                    icon: Icon(
                      LucideIcons.trash,
                      size: 20,
                      color: c.textMuted,
                    ),
                  ),
                  onTap: ref.allowed(Perm.faqsEdit)
                      ? () => _edit(context, ref, existing: faq)
                      : null,
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, {
    Faq? existing,
  }) async {
    final saved = await showKomeroSheet<bool>(
      context,
      title: existing == null ? context.l.addNew : context.l.edit,
      subtitle: context.l.faqs,
      builder: (_) => _FaqForm(ref: ref, existing: existing),
    );

    if (saved == true) ref.invalidate(faqsProvider);
  }
}

class _FaqForm extends ConsumerStatefulWidget {
  const _FaqForm({required this.ref, this.existing});

  final WidgetRef ref;
  final Faq? existing;

  @override
  ConsumerState<_FaqForm> createState() => _FaqFormState();
}

class _FaqFormState extends ConsumerState<_FaqForm> {
  late final _question = TextEditingController(
    text: widget.existing?.question ?? '',
  );
  late final _answer = TextEditingController(
    text: widget.existing?.answer ?? '',
  );

  bool _busy = false;

  @override
  void dispose() {
    _question.dispose();
    _answer.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final question = _question.text.trim();
    final answer = _answer.text.trim();

    if (question.isEmpty || answer.isEmpty) return;

    setState(() => _busy = true);

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    try {
      await ref
          .read(faqRepositoryProvider)
          .save(id: widget.existing?.id, question: question, answer: answer);

      navigator.pop(true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));

      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _question,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: l.question),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _answer,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: l.answer),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: c.primaryForeground,
                  ),
                )
              : Text(l.save),
        ),
      ],
    );
  }
}
