import 'dart:async';

import 'package:focus_core/storage_queue.dart';
import 'package:test/test.dart';

void main() {
  test('later reads wait for a blocked write, even when it fails', () async {
    final queue = StorageQueue();
    final started = Completer<void>();
    final unblock = Completer<void>();
    final events = <String>[];
    final first = queue.run<void>(() async {
      events.add('start');
      started.complete();
      await unblock.future;
      events.add('fail');
      throw StateError('write failed');
    });
    final failure = expectLater(first, throwsStateError);
    await started.future;
    final second = queue.run(() async => events.add('save'));
    final snapshot = queue.run(() async => List.of(events));
    await Future<void>.delayed(Duration.zero);
    expect(events, ['start']);
    unblock.complete();
    await failure;
    await second;
    expect(await snapshot, ['start', 'fail', 'save']);
  });

  test('a synchronous exception releases the next operation', () async {
    final queue = StorageQueue();
    final failed = queue.run<void>(
      () => throw const FormatException('bad row'),
    );
    final next = queue.run(() async => 42);
    await expectLater(failed, throwsFormatException);
    expect(await next, 42);
  });
}
