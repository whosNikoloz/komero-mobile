import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:komero_mobile/src/core/net/api_client.dart';
import 'package:komero_mobile/src/features/inventory/recognition/camera_picture.dart';
import 'package:komero_mobile/src/features/inventory/recognition/recognition_loop.dart';
import 'package:komero_mobile/src/features/inventory/recognition/recognition_steadier.dart';
import 'package:komero_mobile/src/models/recognition.dart';

RecognizedItem _item(String status, [String ids = '', List<double>? box]) =>
    RecognizedItem.fromJson({
      'status': status,
      'box': box,
      'candidates': [
        for (final id in ids.split(''))
          {
            'score': 0.9,
            'product': {'productId': id, 'name': id},
          },
      ],
    });

void main() {
  group('SteadyOne', () {
    List<String> run(List<RecognizedItem> pictures) {
      final steady = SteadyOne();

      return [
        for (final p in pictures)
          () {
            final (state, list) = steady.add(p);

            return '${state.name} ${list.map((c) => c.productId).join()}'
                .trim();
          }(),
      ];
    }

    test('two pictures that agree name a product, one does not', () {
      expect(run([_item('match', 'A'), _item('match', 'A')]), [
        'checking',
        'found A',
      ]);
      expect(
        run([_item('match', 'A'), _item('match', 'B'), _item('match', 'B')]),
        ['checking', 'checking', 'found B'],
      );
    });

    test('a list settles, and a passing guess drops out of it', () {
      expect(
        run([
          _item('choose', 'AB'),
          for (var i = 0; i < 3; i++) _item('choose', 'A'),
        ]),
        ['checking', 'checking', 'probably A', 'probably A'],
      );
      expect(run([for (var i = 0; i < 3; i++) _item('choose', 'AB')]), [
        'checking',
        'checking',
        'choose AB',
      ]);
    });

    test('nothing known in view', () {
      expect(
        run([for (var i = 0; i < 3; i++) _item('unknown')]).last,
        'unknown',
      );
    });
  });

  test('several: shown when seen twice in one place, nameless ones never', () {
    final steady = SteadySeveral();
    final here = _item('match', 'A', [0.1, 0.1, 0.4, 0.4]);

    expect(steady.add([here]), isEmpty);
    expect(
      steady
          .add([
            here,
            _item('unknown', '', [0, 0, 1, 1]),
          ])
          .single
          .sure,
      isTrue,
    );
    expect(
      steady.add([
        _item('match', 'A', [0.6, 0.6, 0.9, 0.9]),
      ]),
      isEmpty,
    );
  });

  group('the picture', () {
    /// Upright, the top half is red and the bottom half blue; the sensor sees
    /// it turned by [rotation].
    Uint8List sensor(int w, int h, int rotation) {
      final out = Uint8List(w * h * 4);

      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final top = switch (rotation) {
            90 => x < w / 2,
            270 => x >= w / 2,
            _ => y < h / 2,
          };
          out[(y * w + x) * 4 + (top ? 2 : 0)] = 255;
        }
      }

      return out;
    }

    for (final (w, h, rotation) in [
      (160, 90, 90),
      (160, 90, 270),
      (90, 160, 0),
    ]) {
      test('is upright from a sensor turned $rotation', () async {
        final jpeg = await toJpeg(
          FrameData(
            width: w,
            height: h,
            rotation: rotation,
            y: sensor(w, h, rotation),
            yStride: w * 4,
          ),
          square: false,
        );
        final p = img.decodeJpg(jpeg)!;

        expect((p.width, p.height), (90, 160));
        expect(p.getPixel(45, 20).r, greaterThan(200));
        expect(p.getPixel(45, 20).b, lessThan(60));
        expect(p.getPixel(45, 140).b, greaterThan(200));
      });
    }

    test('one product: a square of at most 900, colours from yuv', () async {
      const w = 1920, h = 1080;
      final jpeg = await toJpeg(
        FrameData(
          width: w,
          height: h,
          rotation: 90,
          // Red, as a phone writes it, with u and v side by side.
          y: Uint8List(w * h)..fillRange(0, w * h, 76),
          yStride: w,
          u: Uint8List(w * h ~/ 2)..fillRange(0, w * h ~/ 2, 85),
          v: Uint8List(w * h ~/ 2)..fillRange(0, w * h ~/ 2, 255),
          uvStride: w,
          uvStep: 2,
        ),
        square: true,
      );
      final p = img.decodeJpg(jpeg)!;

      expect((p.width, p.height), (900, 900));
      expect(p.getPixel(450, 450).r, greaterThan(240));
      expect(p.getPixel(450, 450).g, lessThan(20));
      expect(jpeg.length, lessThan(2 * 1024 * 1024));
    });
  });

  group('the loop', () {
    late DateTime clock;
    late List<Completer<List<RecognizedItem>>> sent;
    late List<String> said;
    late RecognitionLoop loop;

    setUp(() {
      clock = DateTime(2026);
      sent = [];
      said = [];
      loop = RecognitionLoop(
        now: () => clock,
        send: (_, {required several}) {
          sent.add(Completer());

          return sent.last.future;
        },
        onOne: (state, _) => said.add(state.name),
        onSeveral: (_) => said.add('several'),
        onProblem: (e) => said.add('problem ${e.status}'),
        onTired: () => said.add('tired'),
      )..start(several: false);
    });

    Future<void> frame([int ms = 0]) async {
      clock = clock.add(Duration(milliseconds: ms));
      unawaited(loop.onFrame((_) async => Uint8List(1)));
      await pumpEventQueue();
    }

    Future<void> answer(RecognizedItem item) async {
      sent.last.complete([item]);
      await pumpEventQueue();
    }

    test('one at a time, half a second apart', () async {
      await frame();
      await frame(5000);
      expect(sent, hasLength(1));

      await answer(_item('unknown'));
      await frame();
      expect(sent, hasLength(2));
      await answer(_item('unknown'));
      await frame(499);
      expect(sent, hasLength(2));
      await frame(1);
      expect(sent, hasLength(3));
    });

    test('nothing is sent or said after it stops', () async {
      await frame();
      loop.stop();
      await answer(_item('unknown'));
      await frame(1000);
      expect(sent, hasLength(1));
      expect(said, isEmpty);
    });

    test('an answer from before a mode change is dropped', () async {
      await frame();
      loop.start(several: true);
      await answer(_item('unknown'));
      expect(said, isEmpty);
    });

    test(
      'a found product stops it, and does not open twice in a row',
      () async {
        Future<void> twice(String id) async {
          for (var i = 0; i < 2; i++) {
            await frame(500);
            await answer(_item('match', id));
          }
        }

        await twice('A');
        expect(said.last, 'found');
        await frame(1000);
        expect(sent, hasLength(2));

        loop.start(several: false);
        await twice('A');
        expect(said.last, 'probably');
        await twice('B');
        expect(said.last, 'found');
      },
    );

    test('live: names one after another without stopping', () async {
      loop = RecognitionLoop(
        now: () => clock,
        live: true,
        send: (_, {required several}) {
          sent.add(Completer());

          return sent.last.future;
        },
        onOne: (state, list) =>
            said.add('${state.name} ${list.firstOrNull?.productId}'),
        onSeveral: (_) {},
        onProblem: (_) {},
        onTired: () => said.add('tired'),
      )..start(several: false);

      for (final id in ['A', 'A', 'A', 'B', 'B']) {
        await frame(500);
        await answer(_item('match', id));
      }
      expect(said.where((s) => s.startsWith('found')), [
        'found A',
        'found A',
        'found B',
      ]);

      // Half a minute counts from the last new product.
      await frame(29000);
      expect(said, isNot(contains('tired')));
      await answer(_item('match', 'B'));
      await frame(1000);
      expect(said.last, 'tired');
    });

    test('waits as long as the server asks', () async {
      await frame();
      sent.last.completeError(
        ApiException(429, '', retryAfter: const Duration(seconds: 7)),
      );
      await pumpEventQueue();
      await frame(6999);
      expect(sent, hasLength(1));
      await frame(1);
      expect(sent, hasLength(2));
    });

    for (final (name, problem, seconds) in [
      ('too many', ApiException(429, ''), 10),
      ('busy', ApiException(503, '', errorCode: 'recognition_busy'), 2),
      ('no connection', ApiException(0, ''), 3),
      (
        'down',
        ApiException(
          503,
          '',
          errorCode: 'recognition_unavailable',
          retryAfter: const Duration(seconds: 5),
        ),
        30,
      ),
    ]) {
      test('waits $seconds s when the answer is: $name', () async {
        await frame();
        sent.last.completeError(problem);
        await pumpEventQueue();
        // A fresh start, so the half-minute rest does not come first.
        loop.start(several: false);
        await frame(seconds * 1000 - 1);
        expect(sent, hasLength(1));
        await frame(1);
        // At 30 s the rest is due as well; the next start sends.
        if (sent.length == 1) {
          loop.start(several: false);
          await frame();
        }
        expect(sent, hasLength(2));
      });
    }

    test('a refusal ends it', () async {
      await frame();
      sent.last.completeError(ApiException(403, 'no'));
      await pumpEventQueue();
      await frame(60000);
      expect(sent, hasLength(1));
      expect(said, ['problem 403']);
    });

    test('rests after half a minute', () async {
      await frame(30000);
      await frame(1000);
      expect(sent, isEmpty);
      expect(said, ['tired']);
    });
  });
}
