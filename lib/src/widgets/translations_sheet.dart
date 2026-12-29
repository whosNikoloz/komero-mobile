import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/tokens.dart';
import '../data/admin_repositories.dart';

/// A record's translated text, in the shape the API stores it:
/// `{ "ka": { "Name": "...", "Description": "..." } }`.
///
/// The outer key is a language code, the inner one a *field name in the
/// backend's casing* — `Name`, not `name`. What comes back can be camelCased
/// by the serializer, so reads go through [translationOf] rather than a plain
/// lookup.
typedef EntityTranslations = Map<String, Map<String, String>>;

/// Reads one field out of one language, tolerating the casing the backend
/// serializes dictionary keys in.
String translationOf(
  EntityTranslations translations,
  String locale,
  String field,
) {
  final fields = translations[locale];

  if (fields == null) return '';

  final exact = fields[field];

  if (exact != null) return exact;

  final lower = field.toLowerCase();

  for (final entry in fields.entries) {
    if (entry.key.toLowerCase() == lower) return entry.value;
  }

  return '';
}

/// Pulls translations out of a record as the API returned it. Anything that
/// is not a `{locale: {field: text}}` map reads as "nothing translated yet".
EntityTranslations translationsFromRaw(Object? raw) {
  if (raw is! Map) return {};

  final out = <String, Map<String, String>>{};

  for (final entry in raw.entries) {
    final fields = entry.value;

    if (fields is! Map) continue;

    out['${entry.key}'] = {
      for (final f in fields.entries)
        if (f.value != null) '${f.key}': '${f.value}',
    };
  }

  return out;
}

/// How many languages carry at least one non-empty value — what the row that
/// opens this sheet shows, so the operator can see at a glance that a record
/// is translated without opening it.
int translatedLanguageCount(EntityTranslations translations) => translations
    .values
    .where((fields) => fields.values.any((v) => v.trim().isNotEmpty))
    .length;

/// The strip above a form's translatable fields: the store's own language
/// first, then every other language it publishes in. Picking one switches
/// what the fields below are editing, so a translation is typed in the same
/// input as the original rather than behind a sheet of its own.
///
/// Hides itself when the store has only one language — there is nothing to
/// switch between, and an empty control is worse than no control.
class LanguageBar extends ConsumerWidget {
  const LanguageBar({
    super.key,
    required this.locale,
    required this.onChanged,
  });

  /// The language being edited. Null is the store's default, i.e. the
  /// record's own fields.
  final String? locale;

  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final languages = ref.watch(storeLanguagesProvider).value ?? const [];

    if (languages.length < 2) return const SizedBox.shrink();

    // The store's own language, under whatever name the store gave it. A
    // tenant that flags none is treated as having the first one as default,
    // which is what the storefront falls back to as well.
    final fallback = languages.firstWhere(
      (x) => x.isDefault,
      orElse: () => languages.first,
    );
    final others = [for (final x in languages) if (x.code != fallback.code) x];

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _Chip(
              label: fallback.name,
              isSelected: locale == null,
              onTap: () => onChanged(null),
            ),
            for (final lang in others) ...[
              const SizedBox(width: 8),
              _Chip(
                label: lang.name,
                isSelected: locale == lang.code,
                onTap: () => onChanged(lang.code),
              ),
            ],
            const SizedBox(width: 8),
            Icon(LucideIcons.languages, size: 16, color: c.textMuted),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 14,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
        color: isSelected ? c.primary : c.textSecondary,
      ),
      onSelected: (_) => onTap(),
    );
  }
}

/// The keys a product carries a translation for, in the backend's casing.
const productTranslatableFields = [
  'Name',
  'ShortDescription',
  'Description',
  'MetaTitle',
  'MetaDescription',
];

/// Writes one language's values into [translations], dropping the empties
/// and any camelCased twin of the same field, so one field never travels
/// back to the API as two.
void writeTranslation(
  EntityTranslations translations,
  String locale,
  Map<String, String> values,
) {
  final fields = translations.putIfAbsent(locale, () => {});

  for (final entry in values.entries) {
    fields.removeWhere((k, _) => k.toLowerCase() == entry.key.toLowerCase());

    if (entry.value.trim().isNotEmpty) fields[entry.key] = entry.value;
  }

  // A language left entirely empty is dropped rather than sent as empty
  // strings, which the storefront would show in place of the fallback.
  if (fields.values.every((v) => v.trim().isEmpty)) translations.remove(locale);
}
