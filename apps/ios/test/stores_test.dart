import 'package:flutter_test/flutter_test.dart';
import 'package:random_cue_focus/models.dart';
import 'package:random_cue_focus/stores.dart';

void main() {
  test('settings store migrates legacy notification keys', () async {
    final preferences = _MemoryPreferences({
      'focus.settings.v1':
          '{"focusDurationMinutes":25,"lockScreenNotifications":true}',
    });

    final settings = await SettingsStore(preferences: preferences).load();
    expect(settings.focusDurationMinutes, 25);
    expect(settings.notificationsEnabled, isTrue);
  });

  test('overlapping history updates run in request order', () async {
    final store = SessionStore(preferences: _MemoryPreferences({}));
    final writes = [
      store.appendSession(_session('first')),
      store.appendSession(_session('second')),
      store.updateSessionOutcome(
        'first',
        const SessionOutcomeReport(interruptionBurden: 1),
      ),
      store.updateSessionOutcome(
        'second',
        const SessionOutcomeReport(interruptionBurden: 2),
      ),
      store.updateSessionOutcome(
        'first',
        const SessionOutcomeReport(interruptionBurden: 4),
      ),
    ];
    final snapshot = store.loadSessions();
    await Future.wait(writes);
    for (final sessions in [await snapshot, await store.loadSessions()]) {
      expect(sessions.map((s) => s.id), ['first', 'second']);
      expect(sessions.map((s) => s.outcomeReport?.interruptionBurden), [4, 2]);
    }
    await Future.wait([
      store.appendSession(_session('discard')),
      store.clear(),
      store.appendSession(_session('after')),
    ]);
    expect((await store.loadSessions()).single.id, 'after');
  });

  test('failed save is reported without dropping the next save', () async {
    final store = SessionStore(preferences: _FailOncePreferences());
    final first = store.appendSession(_session('failed'));
    final second = store.appendSession(_session('retried'));
    await expectLater(first, throwsStateError);
    await second;
    expect((await store.loadSessions()).single.id, 'retried');
  });

  test('one corrupt session does not hide valid history', () async {
    final valid = _session('valid').encode();
    final preferences = _MemoryPreferences({
      'focus.sessions.v1': <String>[valid, 'not-json', valid],
    });

    final sessions = await SessionStore(
      preferences: preferences,
    ).loadSessions();
    expect(sessions.map((session) => session.id), ['valid', 'valid']);
  });

  test(
    'preserves newer rows on append and outcome update until clear',
    () async {
      const key = 'focus.sessions.v1';
      const version = currentDataSchemaVersion + 1;
      const newer = '{"schemaVersion":$version, "id":"future","extra":true}';
      const changed = '{"schemaVersion":$version,"promptEvents":{"new":[]}}';
      final original = _session('old').encode();
      final preferences = _MemoryPreferences({
        key: <String>[newer, original, changed],
      });
      final store = SessionStore(preferences: preferences);

      expect((await store.loadSessions()).single.id, 'old');
      await store.appendSession(_session('current'));
      await store.updateSessionOutcome(
        'current',
        const SessionOutcomeReport(interruptionBurden: 0),
      );
      final rows = (await preferences.getStringList(key))!;
      expect(rows, hasLength(4));
      expect(rows.take(3), [newer, original, changed]);
      expect(
        FocusSession.decode(rows.last).outcomeReport!.interruptionBurden,
        0,
      );

      await store.clear();
      expect(await preferences.getStringList(key), isNull);
      expect(await store.loadSessions(), isEmpty);
    },
  );

  test('session outcome update preserves the rest of the session', () async {
    final original = _session('one');
    final preferences = _MemoryPreferences({
      'focus.sessions.v1': <String>[original.encode()],
    });
    final store = SessionStore(preferences: preferences);

    await store.updateSessionOutcome(
      'one',
      SessionOutcomeReport(
        meaningfulProgress: MeaningfulProgressResponse.yes,
        interruptionBurden: 2,
        answeredAt: DateTime(2026, 1, 1, 1),
      ),
    );

    final updated = (await store.loadSessions()).single;
    expect(updated.focusSeconds, original.focusSeconds);
    expect(
      updated.outcomeReport!.meaningfulProgress,
      MeaningfulProgressResponse.yes,
    );
    expect(updated.outcomeReport!.interruptionBurden, 2);
  });
}

class _FailOncePreferences extends _MemoryPreferences {
  _FailOncePreferences() : super({});

  bool _fail = true;

  @override
  Future<void> setStringList(String key, List<String> value) async {
    if (_fail) {
      _fail = false;
      throw StateError('simulated write failure');
    }
    await super.setStringList(key, value);
  }
}

class _MemoryPreferences implements PreferencesBackend {
  _MemoryPreferences(Map<String, Object> values) : _values = Map.of(values);

  final Map<String, Object> _values;

  @override
  Future<String?> getString(String key) async => _values[key] as String?;

  @override
  Future<List<String>?> getStringList(String key) async {
    final value = _values[key] as List<String>?;
    return value == null ? null : List.of(value);
  }

  @override
  Future<void> setString(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> setStringList(String key, List<String> value) async {
    _values[key] = List.of(value);
  }

  @override
  Future<void> remove(String key) async {
    _values.remove(key);
  }
}

FocusSession _session(String id) {
  return FocusSession(
    id: id,
    startedAt: DateTime(2026, 1, 1),
    endedAt: DateTime(2026, 1, 1, 1),
    plannedFocusSeconds: 600,
    focusSeconds: 300,
    restSeconds: 0,
    completed: false,
    modeName: 'test',
    promptEvents: const [],
  );
}
