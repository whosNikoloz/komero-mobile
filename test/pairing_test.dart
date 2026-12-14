import 'package:flutter_test/flutter_test.dart';
import 'package:komero_mobile/src/data/pairing.dart';

void main() {
  test('reads the admin panel QR', () {
    final pairing = PairingCode.parse('komero://pair?h=wonder.ge&c=abc123');

    expect(pairing?.host, 'wonder.ge');
    expect(pairing?.code, 'abc123');
    expect(pairing?.claimUrl, 'https://wonder.ge/api/admin/mobile-pair/claim');
  });

  test('keeps the port, and a dev store is reached over plain HTTP', () {
    // The claim host is not always the tenant domain: dev and b2b hosts differ.
    final local = PairingCode.parse('komero://pair?h=192.168.1.20%3A3000&c=abc');

    expect(local?.host, '192.168.1.20:3000');
    expect(local?.claimUrl, 'http://192.168.1.20:3000/api/admin/mobile-pair/claim');
    expect(
      PairingCode.parse('komero://pair?h=localhost%3A3001&c=abc')?.claimUrl,
      'http://localhost:3001/api/admin/mobile-pair/claim',
    );
  });

  test('is not fooled by another QR', () {
    // A product barcode, a URL, a half-formed code: all must read as "not ours"
    // rather than as a store to send a code to.
    for (final raw in [
      '5901234123457',
      'https://wonder.ge/',
      'komero://pair?h=wonder.ge',
      'komero://pair?c=abc123',
      'komero://other?h=wonder.ge&c=abc123',
      'https://evil.com/pair?h=wonder.ge&c=abc123',
      '',
    ]) {
      expect(PairingCode.parse(raw), isNull, reason: raw);
    }
  });
}
