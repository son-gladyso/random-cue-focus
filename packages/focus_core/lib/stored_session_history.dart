import 'dart:convert';

import 'src/models.dart';

typedef _Entry = ({int index, FocusSession session});

/// One read of the platforms' list of encoded sessions.
///
/// Keep newer rows in the original list, outside this client's history, metrics
/// and retention limit. Only an explicit clear should remove those rows.
final class StoredSessionHistory {
  StoredSessionHistory._(this._rows, this._entries);

  final List<String> _rows;
  final List<_Entry> _entries;

  factory StoredSessionHistory.decode(Iterable<String> rows) {
    final stored = <String>[];
    final entries = <_Entry>[];
    for (final raw in rows) {
      try {
        final value = jsonDecode(raw);
        if (value is! Map<String, dynamic>) continue;
        final version = value['schemaVersion'];
        // Check before decoding any fields whose shape may have changed.
        if (version is num && version > currentDataSchemaVersion) {
          stored.add(raw);
          continue;
        }
        final session = FocusSession.fromJson(value);
        entries.add((index: stored.length, session: session));
        stored.add(raw);
      } catch (_) {
        // One corrupt entry must not hide the rest of the history.
        continue;
      }
    }
    entries.sort((a, b) {
      final byStart = a.session.startedAt.compareTo(b.session.startedAt);
      return byStart != 0 ? byStart : a.index.compareTo(b.index);
    });
    return StoredSessionHistory._(stored, entries);
  }

  List<FocusSession> get sessions => [
    for (final entry in _entries) entry.session,
  ];

  List<String> withAppended(FocusSession session, {required int limit}) {
    if (limit < 1) throw RangeError.range(limit, 1, null, 'limit');
    final excess = _entries.length + 1 - limit;
    final expired = {
      if (excess > 0)
        for (final entry in _entries.take(excess)) entry.index,
    };
    return [
      for (var i = 0; i < _rows.length; i++)
        if (!expired.contains(i)) _rows[i],
      session.encode(),
    ];
  }

  List<String>? withOutcome(String sessionId, SessionOutcomeReport outcome) {
    for (final entry in _entries) {
      if (entry.session.id == sessionId) {
        final updated = entry.session.copyWith(outcomeReport: outcome);
        return [..._rows]..[entry.index] = updated.encode();
      }
    }
    return null;
  }
}
