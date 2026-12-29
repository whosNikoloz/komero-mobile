import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/product.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/common.dart';
import '../../widgets/editor.dart';
import '../../widgets/translations_sheet.dart';
import '../../widgets/sheet.dart';
import '../auth/access.dart';
import '../../models/perm.dart';
import '../../widgets/press.dart';

/// The parts of the catalog that are lists of names: categories, brands and
/// variant groups. They differ only in which endpoints they call, so they are
/// one screen with three configurations rather than three near-identical ones.
enum CatalogKind { categories, brands, groups }

extension CatalogKindX on CatalogKind {
  String title(L l) => switch (this) {
    CatalogKind.categories => l.categories,
    CatalogKind.brands => l.brands,
    CatalogKind.groups => l.productGroups,
  };

  IconData get icon => switch (this) {
    CatalogKind.categories => LucideIcons.layout_grid,
    CatalogKind.brands => LucideIcons.tag,
    CatalogKind.groups => LucideIcons.layers,
  };

  /// Variant groups are created and filled from the product side — this screen
  /// lists them, but editing one in place is not a thing the API offers.
  bool get isEditable => this != CatalogKind.groups;

  /// Categories and brands hang off each other; variant groups are flat.
  bool get nests => this != CatalogKind.groups;
}

/// Dropped after every edit on this screen, along with the app-wide
/// [categoriesProvider] / [brandsProvider] the filter sheet and the product
/// form read — a rename has to show up in all three places, not just here.
void invalidateCatalog(WidgetRef ref, CatalogKind kind) {
  ref.invalidate(catalogListProvider(kind));

  switch (kind) {
    case CatalogKind.categories:
      ref.invalidate(categoriesProvider);
    case CatalogKind.brands:
      ref.invalidate(brandsProvider);
    case CatalogKind.groups:
      break;
  }
}

final catalogListProvider = StreamProvider.family<List<NamedRef>, CatalogKind>((
  ref,
  kind,
) {
  final catalog = ref.watch(catalogRepositoryProvider);
  final products = ref.watch(productRepositoryProvider);

  return switch (kind) {
    CatalogKind.categories => products.categoriesLive(),
    CatalogKind.brands => products.brandsLive(),
    CatalogKind.groups => catalog.productGroupsLive(),
  };
});

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key, required this.kind});

  final CatalogKind kind;

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  String _query = '';

  /// Branches the user has folded away. Empty to start: the tree opens
  /// expanded, the way the web admin's category tree does.
  final _collapsed = <String>{};

  Future<void> _edit({NamedRef? existing}) async {
    final l = context.l;
    final saved = await showCatalogEditor(
      context,
      ref: ref,
      kind: widget.kind,
      existing: existing,
    );

    if (saved != true || !mounted) return;

    invalidateCatalog(ref, widget.kind);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l.saved)));
  }

  Future<void> _delete(NamedRef item) async {
    final l = context.l;
    final confirmed = await showKomeroSheet<bool>(
      context,
      title: l.deleteItem(item.name),
      subtitle: l.deleteCatalogWarning,
      builder: (_) => const SizedBox.shrink(),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l.delete),
        ),
      ],
    );

    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final catalog = ref.read(catalogRepositoryProvider);

    try {
      if (widget.kind == CatalogKind.categories) {
        await catalog.deleteCategory(item.id);
      } else {
        await catalog.deleteBrand(item.id);
      }

      invalidateCatalog(ref, widget.kind);
      messenger.showSnackBar(SnackBar(content: Text(l.deleted)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final kind = widget.kind;
    final items = ref.watch(catalogListProvider(kind));
    final query = _query.trim().toLowerCase();

    return AppScaffold(
      title: kind.title(l),
      actions: [
        if (ref.allowed(Perm.catalog(kind.name, 'create')))
          IconButton(
            tooltip: l.addNew,
            onPressed: () => _edit(),
            icon: const Icon(LucideIcons.plus),
          ),
        const SizedBox(width: 4),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: l.search,
                prefixIcon: const Icon(LucideIcons.search),
              ),
            ),
          ),
          Expanded(
            child: PullRefresh(
              onRefresh: () async {
                invalidateCatalog(ref, kind);
                await ref.read(catalogListProvider(kind).future);
              },
              child: AsyncView(
                value: items,
                loading: const SkeletonList(rows: 9),
                onRetry: () => ref.invalidate(catalogListProvider(kind)),
                data: (all) {
                  // Categories nest under each other; searching flattens the
                  // tree so a match under an unmatched parent stays reachable.
                  final matches = query.isEmpty
                      ? orderAsTree(
                          all,
                          idOf: (item) => item.id,
                          parentOf: (item) => item.parentId,
                          collapsed: _collapsed,
                        )
                      : [
                          for (final item in all)
                            if (item.name.toLowerCase().contains(query))
                              (item: item, depth: 0, hasChildren: false),
                        ];

                  if (matches.isEmpty) {
                    return EmptyState(message: l.noResults, icon: kind.icon);
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: matches.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, indent: 20, color: c.border),
                    itemBuilder: (_, i) {
                      final item = matches[i].item;
                      final depth = matches[i].depth;
                      final hasChildren = matches[i].hasChildren;

                      return ListTile(
                        contentPadding: EdgeInsets.only(
                          left: 12 + depth * 18,
                          right: 8,
                        ),
                        horizontalTitleGap: 6,
                        minLeadingWidth: 28,
                        leading: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TreeTwisty(
                              hasChildren: hasChildren,
                              isExpanded: !_collapsed.contains(item.id),
                              onToggle: () => setState(() {
                                if (!_collapsed.remove(item.id)) {
                                  _collapsed.add(item.id);
                                }
                              }),
                            ),
                            if (kind.nests) ...[
                              EntityThumb(
                                path: item.image,
                                size: 40,
                                icon: kind.icon,
                                zoomable: true,
                              ),
                              const SizedBox(width: 6),
                            ],
                          ],
                        ),
                        title: Text(
                          item.name,
                          style: TextStyle(
                            fontSize: 15,
                            // A branch reads heavier than its leaves, so the
                            // tree's shape is legible without counting indents.
                            fontWeight: hasChildren
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: c.text,
                          ),
                        ),
                        trailing:
                            kind.isEditable &&
                                ref.allowed(Perm.catalog(kind.name, 'delete'))
                            ? IconButton(
                                tooltip: l.delete,
                                onPressed: () => _delete(item),
                                icon: Icon(
                                  LucideIcons.trash,
                                  size: 20,
                                  color: c.textMuted,
                                ),
                              )
                            : null,
                        onTap:
                            kind.isEditable &&
                                ref.allowed(Perm.catalog(kind.name, 'edit'))
                            ? () => _edit(existing: item)
                            : null,
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Create or rename one catalog entry, and say what it hangs under.
/// Returns true when something was saved.
Future<bool?> showCatalogEditor(
  BuildContext context, {
  required WidgetRef ref,
  required CatalogKind kind,
  NamedRef? existing,
}) {
  final l = context.l;
  final name = TextEditingController(text: existing?.name ?? '');
  // The parent lives outside the sheet body so the pinned Save button reads
  // the same value the picker row writes.
  final parent = ValueNotifier<String?>(existing?.parentId);
  final translations = ValueNotifier<EntityTranslations>(
    existing?.translations ?? {},
  );

  /// The record's own name — the store language's. The field above may be
  /// showing a translation instead, so Save reads this rather than the
  /// controller.
  final defaultName = ValueNotifier<String>(existing?.name ?? '');

  return showKomeroSheet<bool>(
    context,
    onClosed: () {
      name.dispose();
      parent.dispose();
      translations.dispose();
      defaultName.dispose();
    },
    title: existing == null ? l.addNew : l.edit,
    subtitle: kind.title(l),
    builder: (_) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Variant groups are a flat list; only categories and brands nest,
        // and only they are shown to shoppers in their own language.
        if (kind.nests)
          _NameInEveryLanguage(
            name: name,
            defaultName: defaultName,
            translations: translations,
          )
        else
          TextField(
            controller: name,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (v) => defaultName.value = v,
            decoration: InputDecoration(labelText: l.name),
          ),
        if (kind.nests) ...[
          const SizedBox(height: 12),
          _ParentRow(kind: kind, existing: existing, parent: parent),
        ],
      ],
    ),
    actions: [
      _SaveCatalogButton(
        ref: ref,
        kind: kind,
        existing: existing,
        name: defaultName,
        parent: parent,
        translations: translations,
      ),
    ],
  );
}

/// The record's name, in whichever language the bar above it has selected.
///
/// A category has one field a shopper reads, so its translation belongs in
/// that field rather than behind a sheet: pick a language, type the name.
class _NameInEveryLanguage extends StatefulWidget {
  const _NameInEveryLanguage({
    required this.name,
    required this.defaultName,
    required this.translations,
  });

  /// What is on screen — the store language's name, or a translation.
  final TextEditingController name;

  /// Always the store language's name, whatever the field is showing.
  final ValueNotifier<String> defaultName;

  final ValueNotifier<EntityTranslations> translations;

  @override
  State<_NameInEveryLanguage> createState() => _NameInEveryLanguageState();
}

class _NameInEveryLanguageState extends State<_NameInEveryLanguage> {
  String? _locale;

  /// Every keystroke lands where the current language keeps it, so Save
  /// never has to guess which language the field was last showing.
  void _write(String value) {
    if (_locale == null) {
      widget.defaultName.value = value;
    } else {
      writeTranslation(widget.translations.value, _locale!, {'Name': value});
    }
  }

  void _switch(String? next) {
    if (next == _locale) return;

    _write(widget.name.text);

    setState(() {
      _locale = next;
      widget.name.text = next == null
          ? widget.defaultName.value
          : translationOf(widget.translations.value, next, 'Name');
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LanguageBar(locale: _locale, onChanged: _switch),
        TextField(
          controller: widget.name,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          onChanged: _write,
          decoration: InputDecoration(
            labelText: l.name,
            // What a shopper sees in this language until it is filled in.
            hintText: _locale == null ? null : widget.defaultName.value,
          ),
        ),
      ],
    );
  }
}

/// The "sits under" row: picks the parent out of the same tree the list
/// draws, with the entry itself and everything below it left out — a branch
/// cannot be moved inside its own child.
class _ParentRow extends ConsumerWidget {
  const _ParentRow({
    required this.kind,
    required this.existing,
    required this.parent,
  });

  final CatalogKind kind;
  final NamedRef? existing;
  final ValueNotifier<String?> parent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final all =
        ref.watch(catalogListProvider(kind)).value ?? const <NamedRef>[];
    final options = [
      for (final item in all)
        if (!_isSelfOrBelow(all, item, existing?.id)) item,
    ];

    return ValueListenableBuilder<String?>(
      valueListenable: parent,
      builder: (context, picked, _) => EditorRow(
        icon: LucideIcons.folder_tree,
        label: l.parent,
        // The whole trail, not just the parent's name: where a branch
        // lands is the thing being decided here, and "Audio" alone does
        // not say which "Audio".
        value: _trail(all, picked) ?? l.topLevel,
        onTap: () async {
          final chosen = await pickOne<NamedRef>(
            context,
            title: l.parent,
            items: options,
            labelOf: (item) => item.name,
            selected: _refOf(all, picked),
            // "Nothing picked" means something specific here.
            noneLabel: l.topLevel,
            idOf: (item) => item.id,
            parentOf: (item) => item.parentId,
          );

          // null is "backed out"; a result carrying null is "top level".
          if (chosen != null) parent.value = chosen.value?.id;
        },
      ),
    );
  }

  static NamedRef? _refOf(List<NamedRef> items, String? id) {
    for (final item in items) {
      if (item.id == id) return item;
    }

    return null;
  }

  /// `Electronics › Audio › Headphones`, walked up from [id]. Null when
  /// nothing is picked, which reads as top level.
  static String? _trail(List<NamedRef> items, String? id) {
    var at = _refOf(items, id);

    if (at == null) return null;

    final parts = <String>[];

    // Bounded by the list length, so a parent chain already looping in the
    // data cannot hang the row.
    for (var hops = 0; hops <= items.length && at != null; hops++) {
      parts.insert(0, at.name);
      at = _refOf(items, at.parentId);
    }

    return parts.join(' › ');
  }

  /// Walks [candidate] up its parents: if the entry being edited is anywhere
  /// on that chain, picking it would make a loop.
  static bool _isSelfOrBelow(
    List<NamedRef> all,
    NamedRef candidate,
    String? editedId,
  ) {
    if (editedId == null) return false;

    var at = candidate;

    // Bounded by the list length, so a parent chain already looping in the
    // data cannot hang the picker.
    for (var hops = 0; hops <= all.length; hops++) {
      if (at.id == editedId) return true;

      final up = _refOf(all, at.parentId);

      if (up == null) return false;

      at = up;
    }

    return true;
  }
}

class _SaveCatalogButton extends StatefulWidget {
  const _SaveCatalogButton({
    required this.ref,
    required this.kind,
    required this.existing,
    required this.name,
    required this.parent,
    required this.translations,
  });

  final WidgetRef ref;
  final CatalogKind kind;
  final NamedRef? existing;
  final ValueNotifier<String> name;
  final ValueNotifier<String?> parent;
  final ValueNotifier<EntityTranslations> translations;

  @override
  State<_SaveCatalogButton> createState() => _SaveCatalogButtonState();
}

class _SaveCatalogButtonState extends State<_SaveCatalogButton> {
  bool _busy = false;

  Future<void> _save() async {
    final name = widget.name.value.trim();

    if (name.isEmpty) return;

    setState(() => _busy = true);

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final catalog = widget.ref.read(catalogRepositoryProvider);

    try {
      switch (widget.kind) {
        case CatalogKind.categories:
          await catalog.saveCategory(
            id: widget.existing?.id,
            name: name,
            parentId: widget.parent.value,
            translations: widget.translations.value,
          );
        case CatalogKind.brands:
          await catalog.saveBrand(
            id: widget.existing?.id,
            name: name,
            parentId: widget.parent.value,
            translations: widget.translations.value,
          );
        case CatalogKind.groups:
          await catalog.createProductGroup(name);
      }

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

    return FilledButton(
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
    );
  }
}
