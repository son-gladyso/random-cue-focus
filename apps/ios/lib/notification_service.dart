import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';

/// Goal-check notification category with answer buttons.
///
/// Both actions open the app (`foreground`), so the answer is handled by the
/// running engine in the main isolate and never needs a background isolate to
/// hand data across. Dismissing the notification is the way to not answer.
final goalCheckCategory = DarwinNotificationCategory(
  goalCheckNotificationCategory,
  actions: [
    DarwinNotificationAction.plain(
      goalCheckOnTaskActionId,
      '仍在目标',
      options: const {DarwinNotificationActionOption.foreground},
    ),
    DarwinNotificationAction.plain(
      goalCheckOffTaskActionId,
      '刚刚走神',
      options: const {DarwinNotificationActionOption.foreground},
    ),
  ],
);

/// One scheduled goal-check notification.
class PlannedGoalCheckNotification {
  const PlannedGoalCheckNotification({
    required this.id,
    required this.promptId,
    required this.secondsFromNow,
  });

  final int id;

  /// Payload; equals the engine's prompt ID for the same check.
  final String promptId;
  final int secondsFromNow;
}

/// Which goal checks still need a notification, keeping each check's index in
/// the full plan so its payload matches the engine's prompt ID even when the
/// session resumes part-way through.
List<PlannedGoalCheckNotification> plannedGoalCheckNotifications({
  required String sessionId,
  required List<PromptCue> cues,
  required int elapsedSeconds,
  int limit = 48,
}) {
  final planned = <PlannedGoalCheckNotification>[];
  for (var index = 0; index < cues.length && planned.length < limit; index++) {
    final cue = cues[index];
    if (cue.offsetSeconds <= elapsedSeconds) continue;
    planned.add(
      PlannedGoalCheckNotification(
        id: stableNotificationId(sessionId, cue.offsetSeconds),
        promptId: goalCheckPromptId(sessionId, index),
        secondsFromNow: cue.offsetSeconds - elapsedSeconds,
      ),
    );
  }
  return planned;
}

int stableNotificationId(String sessionId, int offset) {
  return (sessionId.hashCode ^ offset.hashCode) & 0x7fffffff;
}

class NotificationService {
  static const _pendingNotifications = MethodChannel(
    'random_cue_focus/pending_notifications',
  );
  static const _notificationDetails = NotificationDetails(
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentSound: false,
      threadIdentifier: 'random-cue-focus',
    ),
  );

  final _answers = StreamController<GoalCheckAnswer>.broadcast();
  final _plugin = FlutterLocalNotificationsPlugin();
  final _checkIds = <(String, int), int>{};

  // Clearing one answer must not supersede the rest of an in-flight plan.
  Future<void> clearGoalCheck({
    required String sessionId,
    required int offsetSeconds,
  }) {
    final result = _queue.then((_) async {
      final key = (sessionId, offsetSeconds);
      final id = _checkIds[key];
      if (id == null) return;
      await _plugin.cancel(id: id);
      _checkIds.remove(key);
    });
    _queue = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  var _initialized = false;
  Future<void> _queue = Future<void>.value();
  Object? _latestCommand;
  int _nextNotificationId = 0x40000000;

  /// Answers chosen from goal-check notification buttons.
  Stream<GoalCheckAnswer> get goalCheckAnswers => _answers.stream;

  /// Routes a notification response to [goalCheckAnswers]. Plain taps and
  /// other notifications are ignored.
  @visibleForTesting
  void handleResponse(NotificationResponse response) {
    final answer = parseGoalCheckAnswer(
      actionId: response.actionId,
      payload: response.payload,
    );
    if (answer != null) _answers.add(answer);
  }

  Future<void> _initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    try {
      final localTimezone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(localTimezone.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }
    final darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      notificationCategories: [goalCheckCategory],
    );
    final settings = InitializationSettings(iOS: darwin);
    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: handleResponse,
    );
    _initialized = true;
  }

  Future<void> cancelScheduled() => _enqueue((_) async {
    await _clearPendingFocus();
  });

  Future<void> scheduleFocusFallback({
    required String sessionId,
    required FocusSettings settings,
    required List<PromptCue> cues,
    required int elapsedSeconds,
  }) {
    final requestedAt = DateTime.now();
    final checks = plannedGoalCheckNotifications(
      sessionId: sessionId,
      cues: cues,
      elapsedSeconds: elapsedSeconds,
    );
    return _enqueue((command) async {
      final occupiedIds = await _clearPendingFocus();
      if (!settings.lockScreenNotifications || command != _latestCommand) {
        return;
      }

      await _initialize();
      if (command != _latestCommand) return;
      final granted = await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: false, sound: false);
      if (granted != true || command != _latestCommand) return;

      Future<void> schedule(
        int offset,
        String title,
        String body, {
        String? promptId,
      }) async {
        final deadline = requestedAt.add(
          Duration(seconds: offset - elapsedSeconds),
        );
        if (command != _latestCommand || !deadline.isAfter(DateTime.now())) {
          return;
        }
        final id = _allocateId(occupiedIds);
        if (promptId != null) _checkIds[(sessionId, offset)] = id;
        await _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: tz.TZDateTime.from(deadline, tz.local),
          notificationDetails: promptId == null
              ? _notificationDetails
              : const NotificationDetails(
                  iOS: DarwinNotificationDetails(
                    presentAlert: true,
                    presentSound: false,
                    threadIdentifier: 'random-cue-focus',
                    categoryIdentifier: goalCheckNotificationCategory,
                  ),
                ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: promptId ?? 'random-cue-focus:v1:$sessionId',
        );
      }

      try {
        for (final check in checks) {
          if (command != _latestCommand) return;
          await schedule(
            elapsedSeconds + check.secondsFromNow,
            '目标检查',
            settings.sessionGoal.isEmpty
                ? '还在做刚才决定的事吗？可忽略；未响应不会被视为失败。'
                : '当前目标：${settings.sessionGoal}',
            promptId: check.promptId,
          );
        }
        await schedule(
          settings.focusDurationSeconds,
          '专注结束',
          '这一轮计时已结束。你可以休息，或先记录下一步。',
        );
      } catch (_) {
        // A failed add may already have reached iOS. Reconcile by ownership.
        try {
          await _clearPendingFocus();
        } catch (error) {
          debugPrint('Notification rollback failed: $error');
        }
        rethrow;
      }
    });
  }

  Future<void> _enqueue(Future<void> Function(Object) operation) {
    final command = Object();
    _latestCommand = command;
    final result = _queue.then((_) => operation(command));
    // Report the original failure to the caller and keep accepting commands.
    _queue = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<Set<String>> _clearPendingFocus() async {
    var pending = await _readPending();
    for (
      var attempt = 0;
      pending.containsValue(true) && attempt < 3;
      attempt++
    ) {
      if (attempt > 0) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      await _pendingNotifications.invokeMethod<void>('removePendingFocus');
      pending = await _readPending();
    }
    if (pending.containsValue(true)) {
      throw StateError('Focus reminders are still pending after cancellation.');
    }
    _checkIds.clear();
    return pending.keys.toSet();
  }

  Future<Map<String, bool>> _readPending() async {
    final pending = await _pendingNotifications.invokeMapMethod<String, bool>(
      'pending',
    );
    if (pending == null) {
      throw StateError('iOS did not return the pending notification queue.');
    }
    return pending;
  }

  int _allocateId(Set<String> occupiedIds) {
    // Avoid IDs currently used by any other pending notification and avoid
    // reusing IDs from an earlier plan in the same process.
    while (true) {
      final id = _nextNotificationId;
      _nextNotificationId = id == 0x7fffffff ? 0x40000000 : id + 1;
      if (occupiedIds.add(id.toString())) return id;
    }
  }
}
