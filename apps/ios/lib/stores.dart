import 'package:focus_core/storage_queue.dart';
import 'package:focus_core/stored_session_history.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

abstract interface class PreferencesBackend {
  Future<String?> getString(String key);
  Future<List<String>?> getStringList(String key);
  Future<void> setString(String key, String value);
  Future<void> setStringList(String key, List<String> value);
  Future<void> remove(String key);
}

class SharedPreferencesBackend implements PreferencesBackend {
  SharedPreferencesBackend({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> getString(String key) => _preferences.getString(key);

  @override
  Future<List<String>?> getStringList(String key) {
    return _preferences.getStringList(key);
  }

  @override
  Future<void> setString(String key, String value) {
    return _preferences.setString(key, value);
  }

  @override
  Future<void> setStringList(String key, List<String> value) {
    return _preferences.setStringList(key, value);
  }

  @override
  Future<void> remove(String key) => _preferences.remove(key);
}

class SettingsStore {
  SettingsStore({PreferencesBackend? preferences})
    : _preferences = preferences ?? SharedPreferencesBackend();

  static const _settingsKey = 'focus.settings.v1';

  final PreferencesBackend _preferences;

  Future<FocusSettings> load() async {
    final raw = await _preferences.getString(_settingsKey);
    if (raw == null) return const FocusSettings();
    try {
      return FocusSettings.decode(raw);
    } catch (_) {
      return const FocusSettings();
    }
  }

  Future<void> save(FocusSettings settings) {
    return _preferences.setString(_settingsKey, settings.normalized().encode());
  }
}

class SessionStore {
  SessionStore({PreferencesBackend? preferences})
    : _preferences = preferences ?? SharedPreferencesBackend();

  static const _sessionsKey = 'focus.sessions.v1';

  final PreferencesBackend _preferences;

  final _historyQueue = StorageQueue();

  Future<StoredSessionHistory> _loadHistory() async {
    final raw = await _preferences.getStringList(_sessionsKey) ?? const [];
    return StoredSessionHistory.decode(raw);
  }

  Future<List<FocusSession>> loadSessions() => _historyQueue.run(() async {
    return (await _loadHistory()).sessions;
  });

  Future<void> appendSession(FocusSession session) =>
      _historyQueue.run(() async {
        final history = await _loadHistory();
        final rows = history.withAppended(session, limit: 500);
        await _preferences.setStringList(_sessionsKey, rows);
      });

  Future<void> updateSessionOutcome(
    String sessionId,
    SessionOutcomeReport outcome,
  ) => _historyQueue.run(() async {
    final history = await _loadHistory();
    final rows = history.withOutcome(sessionId, outcome);
    if (rows == null) return;
    await _preferences.setStringList(_sessionsKey, rows);
  });

  Future<void> clear() =>
      _historyQueue.run(() => _preferences.remove(_sessionsKey));
}
