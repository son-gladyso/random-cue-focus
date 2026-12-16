import 'dart:convert';
import 'dart:io';

import 'package:focus_core/storage_queue.dart';
import 'package:focus_core/stored_session_history.dart';

import 'models.dart';

class SessionRepository {
  SessionRepository({Directory? baseDirectory})
    : _baseDirectory = baseDirectory ?? _defaultBaseDirectory();

  final Directory _baseDirectory;
  final _settingsQueue = StorageQueue();
  final _historyQueue = StorageQueue();

  File get _settingsFile => File('${_baseDirectory.path}\\settings.json');
  File get _sessionsFile => File('${_baseDirectory.path}\\sessions.json');

  Future<FocusSettings> loadSettings() => _settingsQueue.run(
    () => _loadWithBackup(
      _settingsFile,
      FocusSettings.decode,
      const FocusSettings(),
    ),
  );

  Future<void> saveSettings(FocusSettings settings) =>
      _settingsQueue.run(() async {
        await _ensureDirectory();
        await _writeAtomically(_settingsFile, settings.normalized().encode());
      });

  Future<StoredSessionHistory> _loadHistory() {
    return _loadWithBackup(_sessionsFile, (raw) {
      final values = (jsonDecode(raw) as List).whereType<String>();
      return StoredSessionHistory.decode(values);
    }, StoredSessionHistory.decode(const []));
  }

  Future<List<FocusSession>> loadSessions() => _historyQueue.run(() async {
    return (await _loadHistory()).sessions;
  });

  Future<void> appendSession(FocusSession session) =>
      _historyQueue.run(() async {
        await _ensureDirectory();
        final history = await _loadHistory();
        final rows = history.withAppended(session, limit: 1000);
        await _writeAtomically(_sessionsFile, jsonEncode(rows));
      });

  Future<void> updateSessionOutcome(
    String sessionId,
    SessionOutcomeReport outcome,
  ) => _historyQueue.run(() async {
    await _ensureDirectory();
    final history = await _loadHistory();
    final rows = history.withOutcome(sessionId, outcome);
    if (rows == null) return;
    await _writeAtomically(_sessionsFile, jsonEncode(rows));
  });

  Future<void> clearSessions() => _historyQueue.run(() async {
    for (final file in [
      _sessionsFile,
      _temporaryFile(_sessionsFile),
      _backupFile(_sessionsFile),
    ]) {
      if (await file.exists()) await file.delete();
    }
  });

  Future<void> _ensureDirectory() async {
    if (!await _baseDirectory.exists()) {
      await _baseDirectory.create(recursive: true);
    }
  }

  Future<T> _loadWithBackup<T>(
    File target,
    T Function(String raw) decode,
    T fallback,
  ) async {
    for (final candidate in [target, _backupFile(target)]) {
      try {
        if (await candidate.exists()) {
          return decode(await candidate.readAsString());
        }
      } catch (_) {
        continue;
      }
    }
    return fallback;
  }

  Future<void> _writeAtomically(File target, String contents) async {
    final temporary = _temporaryFile(target);
    final backup = _backupFile(target);
    var originalMoved = false;
    try {
      if (await temporary.exists()) await temporary.delete();
      await temporary.writeAsString(contents, flush: true);
      // A previous interruption may have left the only readable copy here.
      // Keep it until the replacement is in place.
      if (!await backup.exists() && await target.exists()) {
        await target.rename(backup.path);
        originalMoved = true;
      }
      await temporary.rename(target.path);
      if (await backup.exists()) await backup.delete();
    } catch (_) {
      if (!await target.exists() && originalMoved && await backup.exists()) {
        await backup.rename(target.path);
      }
      rethrow;
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  File _temporaryFile(File target) => File('${target.path}.tmp');
  File _backupFile(File target) => File('${target.path}.backup');
}

Directory _defaultBaseDirectory() {
  final appData = Platform.environment['APPDATA'];
  if (appData != null && appData.isNotEmpty) {
    return Directory('$appData\\RandomCueFocusWindows');
  }
  return Directory('${Directory.current.path}\\data');
}

class StatsSummary {
  const StatsSummary({
    required this.todaySeconds,
    required this.totalSeconds,
    required this.completedSessions,
    required this.totalSessions,
    required this.promptCount,
    required this.skipCount,
    required this.hourSeconds,
  });

  final int todaySeconds;
  final int totalSeconds;
  final int completedSessions;
  final int totalSessions;
  final int promptCount;
  final int skipCount;
  final List<int> hourSeconds;

  int get completionPercent {
    if (totalSessions == 0) return 0;
    return (completedSessions / totalSessions * 100).round();
  }
}

class StatsQueryService {
  const StatsQueryService();

  StatsSummary summarize(List<FocusSession> sessions, {DateTime? now}) {
    final clock = now ?? DateTime.now();
    final hours = List<int>.filled(24, 0);
    var todaySeconds = 0;
    var totalSeconds = 0;
    var completed = 0;
    var promptCount = 0;
    var skipCount = 0;

    for (final session in sessions) {
      totalSeconds += session.focusSeconds;
      hours[session.startedAt.hour] += session.focusSeconds;
      promptCount += session.promptEvents
          .where((event) => event.type == PromptResponseType.shown)
          .length;
      skipCount += session.promptEvents
          .where((event) => event.type == PromptResponseType.skipped)
          .length;
      if (session.completed) completed += 1;
      if (session.startedAt.year == clock.year &&
          session.startedAt.month == clock.month &&
          session.startedAt.day == clock.day) {
        todaySeconds += session.focusSeconds;
      }
    }

    return StatsSummary(
      todaySeconds: todaySeconds,
      totalSeconds: totalSeconds,
      completedSessions: completed,
      totalSessions: sessions.length,
      promptCount: promptCount,
      skipCount: skipCount,
      hourSeconds: hours,
    );
  }
}
