import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/stats.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/common.dart';
import '../../widgets/press.dart';
import '../../widgets/select.dart';
import '../inventory/paged_list.dart';
import '../products/product_edit_screen.dart';
import 'stats_range.dart';
import '../../widgets/product_thumb.dart';

final aiConversationProvider = FutureProvider.autoDispose
    .family<AiConversation, String>(
      (ref, id) => ref.watch(statsRepositoryProvider).aiConversation(id),
    );

/// The storefront AI's chats over the shared period, newest first. Read-only,
/// like the web admin's: nobody can reply from here.
class AiConversationsScreen extends ConsumerStatefulWidget {
  const AiConversationsScreen({super.key, this.search = ''});

  /// Opens on this search: a question picked on the AI tab.
  final String search;

  @override
  ConsumerState<AiConversationsScreen> createState() =>
      _AiConversationsScreenState();
}

class _AiConversationsScreenState extends ConsumerState<AiConversationsScreen> {
  late final _text = TextEditingController(text: widget.search);
  late String _search = widget.search.trim();
  AiConversationFilter _filter = AiConversationFilter.all;
  Timer? _wait;

  @override
  void dispose() {
    _wait?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _typed(String text) {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _search = text.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final range = ref.watch(statsRangeProvider);

    return AppScaffold(
      title: l.aiConversations,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
            child: TextField(
              controller: _text,
              onChanged: _typed,
              decoration: InputDecoration(
                prefixIcon: const Icon(LucideIcons.search, size: 20),
                hintText: l.aiConvSearch,
                isDense: true,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
            child: SelectPill<AiConversationFilter>(
              title: l.aiConversations,
              value: _filter,
              maxLabelWidth: 240,
              options: [
                for (final f in AiConversationFilter.values)
                  SelectOption(
                    value: f,
                    label: switch (f) {
                      AiConversationFilter.all => l.all,
                      AiConversationFilter.noProducts => l.aiConvNoProducts,
                      AiConversationFilter.errors => l.aiConvWithErrors,
                      AiConversationFilter.orders => l.aiConvOrderQuestions,
                    },
                  ),
              ],
              onChanged: (f) => setState(() => _filter = f),
            ),
          ),
          Expanded(
            child: PagedList<AiConversationSummary>(
              key: ValueKey((range.from, range.to, _filter, _search)),
              fetch: (page) => ref
                  .read(statsRepositoryProvider)
                  .aiConversations(
                    from: range.from,
                    to: range.to,
                    filter: _filter,
                    search: _search,
                    page: page,
                  ),
              emptyMessage: l.aiConvEmpty,
              emptyIcon: LucideIcons.messages_square,
              countLabel: l.aiConvCount,
              separator: (_) => Divider(height: 1, indent: 20, color: c.border),
              itemBuilder: (_, chat) => _ChatTile(chat),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  const _ChatTile(this.chat);

  final AiConversationSummary chat;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;

    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AiConversationScreen(conversationId: chat.id),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 13, 12, 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chat.firstQuestion,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.3,
                      fontWeight: FontWeight.w500,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 10,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${shortDate(chat.lastAt, locale: context.localeTag)}'
                        '  ·  ${l.aiConvQuestions(chat.turns)}',
                        style: TextStyle(fontSize: 13, color: c.textMuted),
                      ),
                      if (chat.ordered)
                        StatusDot(label: l.aiConvOrdered, color: c.success),
                      if (chat.errors > 0)
                        StatusDot(label: l.aiConvFailed, color: c.error),
                      if (chat.turnsWithoutProducts > 0)
                        StatusDot(label: l.aiConvNoProduct, color: c.warning),
                      if (chat.orderLookups > 0)
                        StatusDot(label: l.aiConvOrderLookup, color: c.info),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(LucideIcons.chevron_right, size: 20, color: c.textDisabled),
          ],
        ),
      ),
    );
  }
}

/// One chat, as the shopper saw it.
class AiConversationScreen extends ConsumerStatefulWidget {
  const AiConversationScreen({super.key, required this.conversationId});

  final String conversationId;

  @override
  ConsumerState<AiConversationScreen> createState() =>
      _AiConversationScreenState();
}

class _AiConversationScreenState extends ConsumerState<AiConversationScreen> {
  late final _scroll = ScrollController()..addListener(_measure);

  /// Whether enough is left below the screen to be worth a way down to it.
  bool _moreBelow = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _measure() {
    if (!mounted || !_scroll.hasClients) return;

    final more = _scroll.position.extentAfter > 200;

    if (more != _moreBelow) setState(() => _moreBelow = more);
  }

  void _toEnd() {
    final end = _scroll.position.maxScrollExtent;

    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(end);
    } else {
      _scroll.animateTo(
        end,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final provider = aiConversationProvider(widget.conversationId);

    return AppScaffold(
      title: l.aiConversation,
      floatingActionButton: _moreBelow
          ? FloatingActionButton.small(
              tooltip: l.scrollToEnd,
              backgroundColor: c.card,
              foregroundColor: c.primary,
              shape: const CircleBorder(),
              onPressed: _toEnd,
              child: const Icon(LucideIcons.arrow_down),
            )
          : null,
      body: AsyncView(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        data: (chat) => PullRefresh(
          onRefresh: () async {
            ref.invalidate(provider);
            await ref.read(provider.future);
          },
          // The first layout and a refresh change what is below without a
          // scroll, so the controller alone would not hear of it.
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (_) {
              _measure();
              return false;
            },
            // A Column, not a lazy list: a list only guesses how long it is,
            // and "the end" would land short of it.
            child: SingleChildScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    children: [
                      Text(
                        [
                          if (chat.turns.isNotEmpty)
                            shortDate(
                              chat.turns.first.at,
                              locale: context.localeTag,
                            ),
                          ?chat.device,
                          l.aiConvReadOnly,
                        ].join('  ·  '),
                        style: TextStyle(fontSize: 13, color: c.textMuted),
                      ),
                      if (chat.ordered)
                        StatusDot(
                          label: l.aiConvOrderedAfter,
                          color: c.success,
                        ),
                    ],
                  ),
                  for (final turn in chat.turns) _Turn(turn),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Turn extends StatelessWidget {
  const _Turn(this.turn);

  final AiConversationTurn turn;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final failed = turn.outcome == 'error';
    final left = turn.outcome == 'cancelled';
    final answer = turn.answer;

    Widget bubble({
      required Widget child,
      required Color color,
      required bool mine,
    }) => Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20).copyWith(
            bottomRight: mine ? const Radius.circular(6) : null,
            bottomLeft: mine ? null : const Radius.circular(6),
          ),
        ),
        child: child,
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          bubble(
            mine: true,
            color: c.primary,
            child: SelectableText(
              turn.question,
              style: TextStyle(
                fontSize: 16,
                height: 1.35,
                color: c.primaryForeground,
              ),
            ),
          ),
          const SizedBox(height: 8),
          bubble(
            mine: false,
            color: failed ? c.error.withValues(alpha: 0.10) : c.surfaceHover,
            child: answer == null || answer.isEmpty
                ? Text(
                    left ? l.aiConvLeftEarly : l.aiConvNoAnswer,
                    style: TextStyle(fontSize: 15, color: c.textMuted),
                  )
                : SelectableText.rich(
                    TextSpan(children: markdownSpans(answer)),
                    style: TextStyle(fontSize: 16, height: 1.4, color: c.text),
                  ),
          ),
          for (final p in turn.products) _ProductLine(p),
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            children: [
              Text(
                '${shortDate(turn.at, locale: context.localeTag)}'
                '  ·  ${(turn.latencyMs / 1000).toStringAsFixed(1)}s',
                style: TextStyle(fontSize: 12, color: c.textMuted),
              ),
              if (failed) StatusDot(label: l.aiConvFailed, color: c.error),
              if (left) StatusDot(label: l.aiConvCancelled, color: c.textMuted),
              if (turn.outcome == 'ok' && turn.products.isEmpty)
                StatusDot(label: l.aiConvNoProduct, color: c.warning),
              if (turn.usedOrderTool)
                StatusDot(label: l.aiConvOrderLookup, color: c.info),
            ],
          ),
        ],
      ),
    );
  }
}

/// A product the answer showed; opens it, unless it is gone.
class _ProductLine extends StatelessWidget {
  const _ProductLine(this.product);

  final AiConversationProduct product;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final name = product.name;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: name == null
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ProductEditScreen(productId: product.id),
              ),
            ),
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            ProductThumb(
              productId: product.id,
              path: product.image,
              size: 44,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                name ?? context.l.aiConvDeletedProduct,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  color: name == null ? c.textMuted : c.text,
                ),
              ),
            ),
            if (name != null)
              Icon(
                LucideIcons.chevron_right,
                size: 20,
                color: c.textDisabled,
              ),
          ],
        ),
      ),
    );
  }
}

/// The little markdown the assistant writes: bold, bullets, headings and links
/// (as their text).
///
/// ponytail: not a markdown parser; tables or code would show their raw marks.
/// Take a package if the assistant starts writing those.
List<TextSpan> markdownSpans(String text) {
  final plain = text
      .replaceAllMapped(RegExp(r'!?\[([^\]]*)\]\([^)]*\)'), (m) => m[1]!)
      .replaceAll(RegExp(r'^\s*[-*]\s+', multiLine: true), '•  ')
      .replaceAllMapped(
        RegExp(r'^#{1,6}\s+(.+)$', multiLine: true),
        (m) => '**${m[1]!.replaceAll('**', '')}**',
      )
      .trim();

  return [
    for (final (i, part) in plain.split('**').indexed)
      if (part.isNotEmpty)
        TextSpan(
          text: part,
          style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null,
        ),
  ];
}
