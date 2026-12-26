import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/src/core/net/offline_queue.dart';

/// The queue's whole job is to not lose an operator's work and to not apply
/// it twice. These are the three rules that make that true.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    // Nothing persisted in a test — there is no app support directory to
    // write to — so the in-memory list is the state under test.
    await OfflineQueue.clear();
  });

  PendingWrite write(String id) => PendingWrite(
    id: id,
    label: 'Order $id',
    method: 'PUT',
    path: 'Order/update-order-status',
    domain: 'wonder.ge',
  );

  test('sends oldest first and empties on success', () async {
    await OfflineQueue.add(write('1'));
    await OfflineQueue.add(write('2'));
    await OfflineQueue.add(write('3'));

    final sent = <String>[];

    await OfflineQueue.flush((w) async => sent.add(w.id));

    expect(sent, ['1', '2', '3'], reason: 'the order they were made in');
    expect(OfflineQueue.pending.value, isEmpty);
  });

  test('stops at the first one that cannot be sent, and keeps the rest', () async {
    await OfflineQueue.add(write('1'));
    await OfflineQueue.add(write('2'));
    await OfflineQueue.add(write('3'));

    final sent = <String>[];

    await OfflineQueue.flush((w) async {
      if (w.id == '2') throw Exception('still offline');

      sent.add(w.id);
    });

    expect(sent, ['1'], reason: 'never reorders around a failure');
    expect(
      OfflineQueue.pending.value.map((w) => w.id),
      ['2', '3'],
      reason: 'the ones behind it wait their turn',
    );
  });

  test('drops a write the server refused, rather than retrying forever', () async {
    await OfflineQueue.add(write('1'));
    await OfflineQueue.add(write('2'));

    final attempted = <String>[];

    await OfflineQueue.flush((w) async {
      attempted.add(w.id);

      // 404: the order is gone. Tomorrow it will still be gone.
      if (w.id == '1') throw const PendingWriteRejected('not found');
    });

    expect(attempted, ['1', '2'], reason: 'a refusal does not block the queue');
    expect(OfflineQueue.pending.value, isEmpty);
  });

  test('says which write was refused', () async {
    await OfflineQueue.add(write('1'));

    final dropped = <String>[];
    final sub = OfflineQueue.dropped.listen(
      (d) => dropped.add('${d.write.id} ${d.reason.errorCode}'),
    );
    addTearDown(sub.cancel);

    await OfflineQueue.flush(
      (_) async => throw const PendingWriteRejected('no', errorCode: 'over'),
    );

    expect(dropped, ['1 over']);
  });

  test('a write added during a flush goes out with it, once', () async {
    await OfflineQueue.add(write('1'));

    final sent = <String>[];

    Future<void> send(PendingWrite w) async {
      sent.add(w.id);
      if (w.id == '1') await OfflineQueue.add(write('2'));
    }

    await Future.wait([OfflineQueue.flush(send), OfflineQueue.flush(send)]);

    expect(sent, ['1', '2']);
    expect(OfflineQueue.pending.value, isEmpty);
  });

  test('a write carries the store it was made for', () async {
    await OfflineQueue.add(write('1'));

    expect(
      OfflineQueue.pending.value.single.domain,
      'wonder.ge',
      reason: 'switching store must not re-aim a pending write at the new one',
    );
  });
}
