import 'dart:async';

/// Runs reads and writes on one store instance in invocation order.
/// Keep the whole read-modify-write operation inside a single call to [run].
final class StorageQueue {
  Future<void> _tail = Future<void>.value();

  Future<T> run<T>(Future<T> Function() operation) async {
    final previous = _tail;
    final finished = Completer<void>();
    _tail = finished.future;
    try {
      await previous;
      return await operation();
    } finally {
      // Propagate errors to the caller without failing subsequent requests.
      finished.complete();
    }
  }
}
