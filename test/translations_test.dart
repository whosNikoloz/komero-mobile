import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/src/features/store/media_screen.dart'
    show formatBytes;
import 'package:komero_mobile/src/models/product.dart';
import 'package:komero_mobile/src/widgets/translations_sheet.dart';

/// The backend serializes dictionary keys in whichever casing it feels like,
/// so a translation read by the wrong name reads as "not translated" and the
/// sheet would quietly offer to write a second copy of the same field.
void main() {
  group('translations', () {
    final raw = {
      'ka': {'Name': 'პერანგი', 'description': 'ბამბა'},
      'ru': {'Name': ''},
    };

    test('reads a field whatever its casing', () {
      final t = translationsFromRaw(raw);

      expect(translationOf(t, 'ka', 'Name'), 'პერანგი');
      expect(translationOf(t, 'ka', 'Description'), 'ბამბა');
      expect(translationOf(t, 'ka', 'MetaTitle'), '');
      expect(translationOf(t, 'de', 'Name'), '');
    });

    test('anything that is not a translations map reads as empty', () {
      expect(translationsFromRaw(null), isEmpty);
      expect(translationsFromRaw('ka'), isEmpty);
      expect(translationsFromRaw({'ka': 'not a map'}), isEmpty);
    });

    test('counts only languages that actually carry text', () {
      expect(translatedLanguageCount(translationsFromRaw(raw)), 1);
    });

    test('a catalog record carries its translations back unchanged', () {
      final ref = NamedRef.fromJson({
        'id': 'c1',
        'name': 'Shirts',
        'translations': raw,
      });

      expect(ref.translations['ka']?['Name'], 'პერანგი');
    });
  });

  test('formatBytes steps up a unit at a time', () {
    expect(formatBytes(0), '0 B');
    expect(formatBytes(512), '512 B');
    expect(formatBytes(1536), '1.5 KB');
    expect(formatBytes(20 * 1024 * 1024), '20 MB');
  });
}
