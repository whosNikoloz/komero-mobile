import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/net/api_client.dart';
import '../../core/rich_text.dart';
import '../../core/theme/tokens.dart';
import '../../data/admin_repositories.dart';
import '../../l10n_ext.dart';
import '../../models/perm.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/common.dart';
import '../../widgets/editor.dart';
import '../../widgets/press.dart';
import '../../widgets/rich_editor.dart';
import '../../widgets/sheet.dart';
import '../../widgets/translations_sheet.dart';
import '../auth/access.dart';
import '../dashboard/dashboard_screen.dart' show meProvider;

final _postProvider = FutureProvider.autoDispose.family<BlogPost, String>(
  (ref, id) => ref.watch(blogRepositoryProvider).post(id),
);

final blogCategoriesProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(blogRepositoryProvider).categories(),
);

final blogTagsProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(blogRepositoryProvider).tags(),
);

/// Writes a post: the same fields as the web admin's form. Pops true once
/// something was saved.
class BlogEditScreen extends ConsumerWidget {
  const BlogEditScreen({super.key, this.postId});

  /// Null writes a new one.
  final String? postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = postId;

    if (id == null) return const _PostForm();

    final post = ref.watch(_postProvider(id));

    // The form only ever opens on the whole post. An update replaces the
    // record, so a form without the text would save the text away.
    if (post.value case final post? when post.raw['content'] is String) {
      return _PostForm(key: ValueKey(id), post: post);
    }

    return AppScaffold(
      title: context.l.edit,
      body: AsyncView(
        value: post,
        onRetry: () => ref.invalidate(_postProvider(id)),
        data: (_) => ErrorState(
          error: context.l.somethingWentWrong,
          onRetry: () => ref.invalidate(_postProvider(id)),
        ),
      ),
    );
  }
}

class _PostForm extends ConsumerStatefulWidget {
  const _PostForm({super.key, this.post});

  final BlogPost? post;

  @override
  ConsumerState<_PostForm> createState() => _PostFormState();
}

class _PostFormState extends ConsumerState<_PostForm> {
  late final Map<String, dynamic> _raw = widget.post?.raw ?? const {};

  /// The translatable fields in the store's own language, by the names the
  /// API keeps translations under.
  late final Map<String, String> _own = {
    'Title': _text('title'),
    'Excerpt': _text('excerpt'),
    'Content': _text('content'),
  };
  late final EntityTranslations _translations = translationsFromRaw(
    _raw['translations'],
  );

  /// The language on screen. Null is the store's own.
  String? _locale;

  late final _title = TextEditingController(text: _own['Title']);
  late final _excerpt = TextEditingController(text: _own['Excerpt']);
  late final _slug = TextEditingController(text: _text('slug'));
  late final _metaTitle = TextEditingController(text: _text('metaTitle'));
  late final _metaDescription = TextEditingController(
    text: _text('metaDescription'),
  );
  late final _metaKeywords = TextEditingController(text: _text('metaKeywords'));

  late bool _featured = _raw['isFeatured'] == true;
  late final Set<String> _categoryIds = {
    for (final t in widget.post?.categories ?? const <BlogTerm>[]) t.id,
  };
  late final Set<String> _tagIds = {
    for (final t in widget.post?.tags ?? const <BlogTerm>[]) t.id,
  };

  late String? _cover = widget.post?.coverImage;
  XFile? _newCover;

  /// Set once a new post exists, so trying again after a failed photo or
  /// publish goes on with that post instead of writing a second one.
  late String? _id = widget.post?.id;

  bool _dirty = false;
  bool _busy = false;

  /// Something reached the server, so the list behind is out of date.
  bool _saved = false;

  String _text(String key) => '${_raw[key] ?? ''}';

  @override
  void dispose() {
    for (final c in [
      _title,
      _excerpt,
      _slug,
      _metaTitle,
      _metaDescription,
      _metaKeywords,
    ]) {
      c.dispose();
    }

    super.dispose();
  }

  void _change(VoidCallback change) => setState(() {
    change();
    _dirty = true;
  });

  String _shown(String field) => _locale == null
      ? _own[field]!
      : translationOf(_translations, _locale!, field);

  void _write(String field, String value) => _change(() {
    if (_locale == null) {
      _own[field] = value;
    } else {
      writeTranslation(_translations, _locale!, {field: value});
    }
  });

  void _switch(String? next) => setState(() {
    _locale = next;
    _title.text = _shown('Title');
    _excerpt.text = _shown('Excerpt');
  });

  Future<void> _editBody() async {
    final l = context.l;
    final html = await editRichText(
      context,
      title: l.postBody,
      subtitle: [
        if (_title.text.trim().isNotEmpty) _title.text.trim(),
        ?_locale?.toUpperCase(),
      ].join(' · '),
      initialHtml: _shown('Content'),
    );

    if (html != null && mounted) _write('Content', html);
  }

  Future<void> _pickCover() async {
    final picked = await pickPhoto(context);

    if (picked != null && mounted) _change(() => _newCover = picked);
  }

  Future<void> _addTerm({
    required String title,
    required Future<String> Function(String name) create,
    required Set<String> selected,
    required VoidCallback reload,
  }) async {
    final l = context.l;
    final name = await promptSheet(
      context,
      title: title,
      label: l.name,
      confirmLabel: l.addNew,
      maxLines: 1,
    );

    if (name == null || name.isEmpty || !mounted) return;

    try {
      final id = await create(name);

      if (!mounted) return;

      reload();
      _change(() => selected.add(id));
    } catch (e) {
      if (mounted) _say(e is ApiException ? e.message : '$e');
    }
  }

  void _say(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  Map<String, dynamic> _body() {
    String? filled(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();

    // The storefront reads a language's own entry before the post's fields. A
    // post written on the web may have one for the store's language too, and
    // left behind it would hide everything changed here.
    final languages = ref.read(storeLanguagesProvider).value ?? const [];
    final own = languages.where((x) => x.isDefault).firstOrNull?.code;

    if (own != null && _translations.containsKey(own)) {
      writeTranslation(_translations, own, {
        for (final field in _own.keys)
          if (translationOf(_translations, own, field).isNotEmpty)
            field: _own[field]!,
      });
    }

    return {
      'title': _own['Title']!.trim(),
      'slug': filled(_slug),
      'content': _own['Content'],
      'excerpt': _own['Excerpt']!.trim().isEmpty
          ? null
          : _own['Excerpt']!.trim(),
      'coverImage': _cover,
      'isFeatured': _featured,
      'authorId': _raw['authorId'] ?? ref.read(meProvider).value?.userId,
      'metaTitle': filled(_metaTitle),
      'metaDescription': filled(_metaDescription),
      'metaKeywords': filled(_metaKeywords),
      'categoryIds': [..._categoryIds],
      'tagIds': [..._tagIds],
      'translations': _translations,
    };
  }

  Future<void> _save({bool publish = false}) async {
    final l = context.l;

    if (_own['Title']!.trim().isEmpty || _own['Content']!.trim().isEmpty) {
      _say(l.postIncomplete);

      return;
    }

    setState(() => _busy = true);

    final repo = ref.read(blogRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      final body = _body();
      final id = _id ?? await repo.createPost(body);

      if (_id != null) await repo.updatePost(id, body);

      _id = id;
      _saved = true;

      if (_newCover case final photo?) {
        await repo.uploadCover(
          id,
          await MultipartFile.fromFile(photo.path, filename: photo.name),
        );
      }

      if (publish) await repo.publish(id);

      if (!mounted) return;

      navigator.pop(true);
      messenger.showSnackBar(
        SnackBar(content: Text(publish ? l.published : l.saved)),
      );
    } catch (e) {
      if (!mounted) return;

      _say(e is ApiException ? e.message : '$e');
      setState(() => _busy = false);
    }
  }

  Future<void> _leave() async {
    final l = context.l;

    if (_busy) return;

    if (_dirty &&
        !await confirmSheet(
          context,
          title: l.discardChanges,
          confirmLabel: l.discard,
          destructive: true,
        )) {
      return;
    }

    if (mounted) Navigator.of(context).pop(_saved);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final translating = _locale != null;
    final isPublished = widget.post?.isPublished ?? false;
    final mayPublish = !isPublished && ref.allowed(Perm.blogPublish);
    final preview = [
      for (final b in htmlToBlocks(_shown('Content')))
        if (b is TextBlock) b.text,
    ].join(' ').replaceAll(RegExp(r'[#*>]+ ?|\n+'), ' ').trim();
    final hasMedia = htmlToBlocks(_shown('Content')).isNotEmpty;

    String? hint(String field) => translating ? _own[field] : null;

    return PopScope(
      canPop: !_dirty && !_busy && !_saved,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.post == null ? l.addNew : l.edit),
        ),
        bottomNavigationBar: BottomAction(
          child: Row(
            children: [
              Expanded(
                child: mayPublish
                    ? OutlinedButton(
                        onPressed: _busy ? null : _save,
                        child: Text(
                          widget.post == null ? l.saveDraft : l.save,
                          textAlign: TextAlign.center,
                        ),
                      )
                    : FilledButton(
                        onPressed: _busy ? null : _save,
                        child: Text(l.save),
                      ),
              ),
              if (mayPublish) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _busy ? null : () => _save(publish: true),
                    child: Text(l.publish, textAlign: TextAlign.center),
                  ),
                ),
              ],
            ],
          ),
        ),
        body: AbsorbPointer(
          absorbing: _busy,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            children: [
              if (_busy) const LinearProgressIndicator(minHeight: 2),
              LanguageBar(locale: _locale, onChanged: _switch),
              const SizedBox(height: 8),
              TextField(
                controller: _title,
                onChanged: (v) => _write('Title', v),
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: l.title,
                  hintText: hint('Title'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _excerpt,
                onChanged: (v) => _write('Excerpt', v),
                minLines: 2,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: l.shortDescription,
                  hintText: hint('Excerpt'),
                  hintMaxLines: 2,
                ),
              ),
              const SizedBox(height: 4),
              EditorRow(
                label: hasMedia ? l.postBody : l.addValue(l.postBody),
                value: hasMedia && preview.isEmpty ? l.photos : preview,
                onTap: _editBody,
              ),
              // The rest is the post's, not a language's.
              if (!translating) ...[
                const SizedBox(height: 24),
                SectionTitle(l.coverImage),
                _Cover(
                  url: _cover,
                  file: _newCover,
                  onPick: _pickCover,
                  onRemove: () => _change(() {
                    _cover = null;
                    _newCover = null;
                  }),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _featured,
                  onChanged: ticked((v) => _change(() => _featured = v)),
                  title: Text(
                    l.featuredPost,
                    style: const TextStyle(fontSize: 16),
                  ),
                  subtitle: Text(
                    l.featuredPostHint,
                    style: TextStyle(fontSize: 13, color: c.textMuted),
                  ),
                ),
                const SizedBox(height: 24),
                SectionTitle(l.categories),
                _Terms(
                  terms: ref.watch(blogCategoriesProvider).value,
                  own: widget.post?.categories ?? const [],
                  selected: _categoryIds,
                  onChanged: () => _change(() {}),
                  addLabel: l.newCategory,
                  onAdd: () => _addTerm(
                    title: l.newCategory,
                    create: (name) =>
                        ref.read(blogRepositoryProvider).createCategory(
                          name,
                          order:
                              ref.read(blogCategoriesProvider).value?.length ??
                              0,
                        ),
                    selected: _categoryIds,
                    reload: () => ref.invalidate(blogCategoriesProvider),
                  ),
                ),
                const SizedBox(height: 24),
                SectionTitle(l.tags),
                _Terms(
                  terms: ref.watch(blogTagsProvider).value,
                  own: widget.post?.tags ?? const [],
                  selected: _tagIds,
                  onChanged: () => _change(() {}),
                  addLabel: l.newTag,
                  onAdd: () => _addTerm(
                    title: l.newTag,
                    create: ref.read(blogRepositoryProvider).createTag,
                    selected: _tagIds,
                    reload: () => ref.invalidate(blogTagsProvider),
                  ),
                ),
                const SizedBox(height: 24),
                SectionTitle(l.seo),
                Text(
                  l.blogSeoHint,
                  style: TextStyle(fontSize: 13, color: c.textSecondary),
                ),
                const SizedBox(height: 12),
                _field(_slug, l.urlHandle),
                _field(_metaTitle, l.metaTitle, max: 70),
                _field(_metaDescription, l.metaDescription, max: 160, lines: 4),
                _field(_metaKeywords, l.metaKeywords),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    int? max,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      onChanged: (_) => _change(() {}),
      maxLength: max,
      minLines: 1,
      maxLines: lines,
      decoration: InputDecoration(labelText: label),
    ),
  );
}

/// The cover in the shape it is shared in, or the place to put one.
class _Cover extends StatelessWidget {
  const _Cover({
    required this.url,
    required this.file,
    required this.onPick,
    required this.onRemove,
  });

  final String? url;

  /// Picked, and uploaded with Save.
  final XFile? file;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final address = absoluteImageUrl(url);
    final filled = file != null || address != null;
    final width =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round();

    final broken = Center(
      child: Icon(LucideIcons.image_off, size: 30, color: c.textMuted),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: c.surfaceHover,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPick,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: file != null
                  ? Image.file(
                      File(file!.path),
                      fit: BoxFit.cover,
                      cacheWidth: width,
                      errorBuilder: (_, _, _) => broken,
                    )
                  : address != null
                  ? CachedNetworkImage(
                      imageUrl: address,
                      fit: BoxFit.cover,
                      memCacheWidth: width,
                      errorWidget: (_, _, _) => broken,
                    )
                  : Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            LucideIcons.image_plus,
                            size: 32,
                            color: c.textSecondary,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l.addPhoto,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: c.text,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l.coverImageHint,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: c.textMuted),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
        if (filled)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              TextButton(onPressed: onPick, child: Text(l.changePhoto)),
              TextButton(
                onPressed: onRemove,
                style: TextButton.styleFrom(foregroundColor: c.error),
                child: Text(l.remove),
              ),
            ],
          ),
      ],
    );
  }
}

/// Categories or tags to pick any number of, and a way to make one more.
class _Terms extends StatelessWidget {
  const _Terms({
    required this.terms,
    required this.own,
    required this.selected,
    required this.onChanged,
    required this.addLabel,
    required this.onAdd,
  });

  /// All the store has. Null while they load.
  final List<BlogTerm>? terms;

  /// The post's, shown even when the store no longer lists them.
  final List<BlogTerm> own;
  final Set<String> selected;
  final VoidCallback onChanged;
  final String addLabel;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final all = {
      for (final t in [...own, ...?terms]) t.id: t.name,
    };

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final MapEntry(key: id, value: name) in all.entries)
          FilterChip(
            label: Text(name),
            selected: selected.contains(id),
            onSelected: (on) {
              on ? selected.add(id) : selected.remove(id);
              onChanged();
            },
          ),
        ActionChip(
          avatar: Icon(LucideIcons.plus, size: 18, color: c.primary),
          label: Text(addLabel),
          onPressed: onAdd,
        ),
      ],
    );
  }
}
