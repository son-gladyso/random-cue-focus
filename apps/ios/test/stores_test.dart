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
