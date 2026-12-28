import 'package:flutter_test/flutter_test.dart';
import 'package:komero_mobile/src/models/product.dart';

void main() {
  test('a brand reads its first photo, in either shape', () {
    String? image(Object? images) =>
        NamedRef.fromJson({'id': 'b', 'name': 'B', 'images': images}).image;

    expect(image(['a.webp', 'b.webp']), 'a.webp');
    expect(image([{'imagePath': 'a.webp', 'isCover': true}]), 'a.webp');
    expect(image(const <dynamic>[]), isNull);
    expect(image(null), isNull);
    expect(NamedRef.fromJson({'id': 'c', 'images': [], 'ogImage': 'og.webp'}).image, 'og.webp');
  });
}
