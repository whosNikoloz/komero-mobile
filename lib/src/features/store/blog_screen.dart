import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/admin_repositories.dart';
import '../../l10n_ext.dart';
import '../../models/perm.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/common.dart';
import '../../widgets/press.dart';
import '../../widgets/select.dart';
import '../../widgets/sheet.dart';
import '../auth/access.dart';
import 'blog_edit_screen.dart';

typedef BlogQuery = ({String search, BlogStatus? status});

final blogPostsProvider = FutureProvider.autoDispose
    .family<List<BlogPost>, BlogQuery>(
      (ref, q) => ref
          .watch(blogRepositoryProvider)
          .posts(search: q.search, status: q.status),
    );

/// Every post of the store, drafts and archive included, and the way into the
/// editor.
class BlogScreen extends ConsumerStatefulWidget {
  const BlogScreen({super.key});

  @override
  ConsumerState<BlogScreen> createState() => _BlogScreenState();
}

class _BlogScreenState extends ConsumerState<BlogScreen> {
  String _search = '';
  BlogStatus? _status;
  Timer? _wait;

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  void _typed(String text) {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _search = text.trim());
    });
  }

  Future<void> _open([BlogPost? post]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => BlogEditScreen(postId: post?.id)),
    );

    if (saved == true) ref.invalidate(blogPostsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final provider = blogPostsProvider((search: _search, status: _status));

    return AppScaffold(
      title: l.blog,
      actions: [
        if (ref.allowed(Perm.blogCreate))
          IconButton(
            tooltip: l.addNew,
            onPressed: _open,
            icon: const Icon(LucideIcons.plus),
          ),
        const SizedBox(width: 4),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: _typed,
                    decoration: InputDecoration(
                      hintText: l.search,
                      prefixIcon: const Icon(LucideIcons.search),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SelectPill<BlogStatus?>(
                  title: l.status,
                  icon: LucideIcons.sliders_horizontal,
                  showLabel: false,
                  maxLabelWidth: 96,
                  value: _status,
                  onChanged: (v) => setState(() => _status = v),
                  options: [
                    SelectOption(value: null, label: l.all),
                    for (final s in BlogStatus.values)
                      SelectOption(value: s, label: blogStatusLabel(l, s)),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: PullRefresh(
              onRefresh: () async {
                ref.invalidate(provider);
                await ref.read(provider.future);
              },
              child: AsyncView(
                value: ref.watch(provider),
                onRetry: () => ref.invalidate(provider),
                data: (items) => items.isEmpty
                    ? EmptyState(
                        message: l.noResults,
                        icon: LucideIcons.newspaper,
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: items.length,
                        separatorBuilder: (_, _) =>
                            Divider(height: 1, indent: 20, color: c.border),
                        itemBuilder: (_, i) => _PostRow(
                          post: items[i],
                          onTap: ref.allowed(Perm.blogEdit)
                              ? () => _open(items[i])
                              : null,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String blogStatusLabel(L l, BlogStatus status) => switch (status) {
  BlogStatus.draft => l.statusDraft,
  BlogStatus.published => l.published,
  BlogStatus.archived => l.statusArchived,
};

class _PostRow extends StatelessWidget {
  const _PostRow({required this.post, required this.onTap});

  final BlogPost post;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
        child: Row(
          children: [
            EntityThumb(
              path: post.coverImage,
              size: 60,
              icon: LucideIcons.newspaper,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    post.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 10,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      StatusDot(
                        label: blogStatusLabel(l, post.status),
                        color: switch (post.status) {
                          BlogStatus.draft => c.warning,
                          BlogStatus.published => c.success,
                          BlogStatus.archived => c.textMuted,
                        },
                      ),
                      if (post.publishedAt != null)
                        Text(
                          shortDate(
                            post.publishedAt,
                            locale: context.localeTag,
                          ),
                          style: TextStyle(fontSize: 12, color: c.textMuted),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            _PostActions(post: post),
          ],
        ),
      ),
    );
  }
}

class _PostActions extends ConsumerStatefulWidget {
  const _PostActions({required this.post});

  final BlogPost post;

  @override
  ConsumerState<_PostActions> createState() => _PostActionsState();
}

class _PostActionsState extends ConsumerState<_PostActions> {
  bool _busy = false;

  Future<void> _run(Future<void> Function(BlogRepository repo) action) async {
    setState(() => _busy = true);

    final messenger = ScaffoldMessenger.of(context);

    try {
      await action(ref.read(blogRepositoryProvider));
      ref.invalidate(blogPostsProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final l = context.l;
    final sure = await confirmSheet(
      context,
      title: l.deleteItem(widget.post.title),
      confirmLabel: l.delete,
      destructive: true,
    );

    if (sure && mounted) await _run((repo) => repo.deletePost(widget.post.id));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final post = widget.post;

    if (_busy) {
      return const SizedBox(
        width: 48,
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    return MoreMenuButton(
      title: post.title,
      actions: [
        if (ref.allowed(Perm.blogPublish)) ...[
          if (!post.isPublished)
            MenuAction(
              label: l.publish,
              icon: LucideIcons.globe,
              onSelected: () => _run((repo) => repo.publish(post.id)),
            ),
          if (post.status != BlogStatus.archived)
            MenuAction(
              label: l.archive,
              icon: LucideIcons.archive,
              onSelected: () => _run((repo) => repo.archive(post.id)),
            ),
        ],
        if (ref.allowed(Perm.blogDelete))
          MenuAction(
            label: l.delete,
            icon: LucideIcons.trash,
            destructive: true,
            onSelected: _delete,
          ),
      ],
    );
  }
}
