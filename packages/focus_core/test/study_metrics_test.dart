import 'dart:convert';

import 'package:focus_core/focus_core.dart';
import 'package:focus_core/stored_session_history.dart';
import 'package:test/test.dart';

void main() {
  test(
    'profiles assignment, missing outcomes, burden, and exposure by arm',
    () {
      final started = DateTime.utc(2026, 8, 27, 8);
      final sessions = [
        _studySession(
          index: 0,
          condition: StudyCondition.noChecks,
          started: started,
          completed: false,
        ),
        _studySession(
          index: 1,
          condition: StudyCondition.sparseChecks,
          started: started.add(const Duration(days: 1)),
          completed: true,
          withCheck: true,
          outcome: SessionOutcomeReport(
            meaningfulProgress: MeaningfulProgressResponse.yes,
            interruptionBurden: 4,
            answeredAt: started.add(const Duration(days: 1, minutes: 21)),
          ),
        ),
        _studySession(
          index: 2,
          condition: StudyCondition.noChecks,
          started: started.add(const Duration(days: 2)),
          completed: true,
          outcome: SessionOutcomeReport(
            meaningfulProgress: MeaningfulProgressResponse.no,
            interruptionBurden: 0,
            answeredAt: started.add(const Duration(days: 2, minutes: 21)),
          ),
        ),
      ];

      final profile = buildLocalStudyDataProfile(
        sessions,
        now: DateTime.utc(2026, 8, 30),
      );

      expect(profile.qualityReport.isAnalysisReady, isTrue);
      expect(profile.hasBothConditions, isTrue);
      expect(profile.pairedBlocks, 1);
      expect(profile.noChecks.assignedSessions, 2);
      expect(profile.noChecks.completedSessions, 1);
      expect(profile.noChecks.meaningfulProgressResponseCoverage, 0.5);
      expect(profile.noChecks.userValuedSessionRate, 0);
      expect(profile.sparseChecks.assignedSessions, 1);
      expect(profile.sparseChecks.exposureRate, 1);
      expect(profile.sparseChecks.checkResponseRate, 1);
      expect(profile.sparseChecks.highBurdenRate, 1);
    },
  );

  group('rewriting stored history', () {
    final now = DateTime.utc(2026, 8, 30);
    const studyRow = {
      'schemaVersion': 5,
      'id': 'old-study',
      'startedAt': '2026-08-27T08:00:00Z',
      'endedAt': '2026-08-27T08:20:00Z',
      'plannedFocusSeconds': 1200,
      'focusSeconds': 1200,
      'completed': true,
      'measurementContext': {
        'studyAssignment': {
          'assignmentId': 'assignment-0',
          'sessionIndex': 0,
          'condition': 'noChecks',
          'assignedAt': '2026-08-27T08:00:00Z',
        },
      },
    };

    test('mixed history keeps its original validation and export versions', () {
      final legacy = FocusSession.fromJson(const {
        'id': 'legacy',
        'startedAt': '2026-08-26T08:00:00Z',
        'endedAt': '2026-08-26T08:20:00Z',
        'plannedFocusSeconds': 1200,
        'focusSeconds': 1200,
        'promptEvents': [
          {
            'event': 'microbreak_end',
            'elapsedSeconds': 300,
            'occurredAt': '2026-08-26T08:05:00Z',
          },
        ],
      });
      final current = _studySession(
        index: 1,
        condition: StudyCondition.sparseChecks,
        started: DateTime.utc(2026, 8, 28, 8),
        completed: true,
        withCheck: true,
      );
      // Store the two older rows out of order. Outcome updates must use the
      // original row position even though the visible history is sorted.
      final history = StoredSessionHistory.decode([
        jsonEncode(studyRow),
        legacy.encode(),
      ]);
      final saved = StoredSessionHistory.decode(
        history.withAppended(current, limit: 3),
      );
      expect(validateMeasurementData(saved.sessions, now: now).issues, isEmpty);
      final updated = StoredSessionHistory.decode(
        saved.withOutcome(
          'old-study',
          SessionOutcomeReport(
            interruptionBurden: 0,
            answeredAt: DateTime.utc(2026, 8, 27, 8, 21),
          ),
        )!,
      ).sessions;
      final profile = buildLocalStudyDataProfile(updated, now: now);
      expect(profile.qualityReport.issues.map((issue) => issue.code), isEmpty);
      expect(profile.isStructurallyReady, isTrue);
      expect(profile.schemaVersions, [5, currentDataSchemaVersion]);
      expect(updated.first.promptEvents.single.type, PromptResponseType.ended);
      expect(updated[1].outcomeReport!.interruptionBurden, 0);
      final export = buildPrivacyPreservingResearchExport(
        updated,
        participantCode: 'P-001',
        exportedAt: now,
      );
      final rows = export['sessions'] as List;
      expect(rows.map((row) => row['dataSchemaVersion']), [
        1,
        5,
        currentDataSchemaVersion,
      ]);
    });

    test(
      'retention counts only readable sessions and keeps newer rows intact',
      () {
        const next = currentDataSchemaVersion + 1;
        const newer = '{"schemaVersion":$next, "id":"future","extra":true}';
        const reshaped = '{"schemaVersion":$next,"promptEvents":{"new":[]}}';
        const recent = '{"id":"recent","startedAt":"2026-08-28T08:00:00Z"}';
        final history = StoredSessionHistory.decode([
          newer,
          recent,
          'not-json',
          jsonEncode(studyRow),
          reshaped,
        ]);
        expect(history.sessions.map((row) => row.id), ['old-study', 'recent']);
        expect(
          history.withOutcome('future', const SessionOutcomeReport()),
          isNull,
        );
        final current = _studySession(
          index: 1,
          condition: StudyCondition.sparseChecks,
          started: DateTime.utc(2026, 8, 29),
          completed: true,
        );
        final appended = history.withAppended(current, limit: 2);
        expect(appended, [newer, recent, reshaped, current.encode()]);
        final reloaded = StoredSessionHistory.decode(appended);
        final export = buildPrivacyPreservingResearchExport(
          reloaded.sessions,
          participantCode: 'P-001',
          exportedAt: now,
        );
        expect(export['sessions'], hasLength(2));
        expect(reloaded.withAppended(current, limit: 1), [
          newer,
          reshaped,
          current.encode(),
        ]);
      },
    );

    test('supported schema versions survive a direct round trip', () {
      for (var version = 1; version <= currentDataSchemaVersion; version++) {
        final row = FocusSession.fromJson({'schemaVersion': version});
        expect(FocusSession.decode(row.encode()).dataSchemaVersion, version);
      }
    });

    test('a newer row cannot be re-encoded as the current schema', () {
      final newer = FocusSession.fromJson({
        ...studyRow,
        'schemaVersion': currentDataSchemaVersion + 1,
        'extra': true,
      });
      expect(newer.encode, throwsFormatException);
    });

    test('current and invalid versions cannot bypass snapshot checks', () {
      for (final version in [-1, 0, currentDataSchemaVersion]) {
        final row = FocusSession.fromJson({
          ...studyRow,
          'schemaVersion': version,
        });
        final reloaded = FocusSession.decode(row.encode());
        final report = validateMeasurementData([reloaded], now: now);
        expect(
          report.issues.map((issue) => issue.code),
          contains('missing_prompt_settings_snapshot'),
          reason: 'Input schema $version',
        );
      }
    });
  });

  test('keeps unavailable denominators null instead of manufacturing zero', () {
    final profile = buildLocalStudyDataProfile(const []);

    expect(profile.hasBothConditions, isFalse);
    expect(profile.isStructurallyReady, isFalse);
    expect(profile.noChecks.meaningfulProgressResponseCoverage, isNull);
    expect(profile.sparseChecks.checkResponseRate, isNull);
  });

  test('a missed check is reported but is not exposure', () {
    final started = DateTime.utc(2026, 8, 27, 8);
    final profile = buildLocalStudyDataProfile([
      _studySession(
        index: 0,
        condition: StudyCondition.noChecks,
        started: started,
        completed: true,
      ),
      _studySession(
        index: 1,
        condition: StudyCondition.sparseChecks,
        started: started.add(const Duration(days: 1)),
        completed: true,
        missedCheck: true,
      ),
    ], now: DateTime.utc(2026, 8, 30));

    expect(profile.qualityReport.isAnalysisReady, isTrue);
    expect(profile.sparseChecks.plannedChecks, 1);
    expect(profile.sparseChecks.missedChecks, 1);
    expect(profile.sparseChecks.shownChecks, 0);
    expect(profile.sparseChecks.exposureRate, 0);
    expect(profile.sparseChecks.checkResponseRate, isNull);
    expect(profile.sparseChecks.toJson()['missedChecks'], 1);
  });

  test('a missed check answered from its notification is exposure', () {
    final started = DateTime.utc(2026, 8, 27, 8);
    final answered = _studySession(
      index: 1,
      condition: StudyCondition.sparseChecks,
      started: started.add(const Duration(days: 1)),
      completed: true,
      missedCheck: true,
      extraEvents: [
        PromptEvent(
          promptId: 'prompt-1',
          elapsedSeconds: 660,
          occurredAt: started.add(const Duration(days: 1, minutes: 11)),
          type: PromptResponseType.onTask,
          responseLatencySeconds: 60,
          channel: PromptChannel.notification,
        ),
      ],
    );
    final profile = buildLocalStudyDataProfile([
      _studySession(
        index: 0,
        condition: StudyCondition.noChecks,
        started: started,
        completed: true,
      ),
      answered,
    ], now: DateTime.utc(2026, 8, 30));

    expect(profile.qualityReport.issues, isEmpty);
    expect(profile.sparseChecks.shownChecks, 0);
    expect(profile.sparseChecks.missedChecksAnsweredByNotification, 1);
    expect(profile.sparseChecks.reachedChecks, 1);
    expect(profile.sparseChecks.exposureRate, 1);
    expect(profile.sparseChecks.checkResponseRate, 1);
  });
}

FocusSession _studySession({
  required int index,
  required StudyCondition condition,
  required DateTime started,
  required bool completed,
  bool withCheck = false,
  bool missedCheck = false,
  List<PromptEvent> extraEvents = const [],
  SessionOutcomeReport? outcome,
}) {
  final plannedOffsets = withCheck || missedCheck ? const [600] : const <int>[];
  final events = missedCheck
      ? [
          PromptEvent(
            promptId: 'prompt-$index',
            plannedOffsetSeconds: 600,
            elapsedSeconds: 600,
            occurredAt: started.add(const Duration(minutes: 10)),
            type: PromptResponseType.missed,
          ),
        ]
      : withCheck
      ? [
          PromptEvent(
            promptId: 'prompt-$index',
            plannedOffsetSeconds: 600,
            elapsedSeconds: 600,
            occurredAt: started.add(const Duration(minutes: 10)),
            type: PromptResponseType.shown,
          ),
          PromptEvent(
            promptId: 'prompt-$index',
            responseLatencySeconds: 2,
            elapsedSeconds: 602,
            occurredAt: started.add(const Duration(minutes: 10, seconds: 2)),
            type: PromptResponseType.onTask,
          ),
        ]
      : const <PromptEvent>[];
  return FocusSession(
    id: 'session-$index',
    startedAt: started,
    endedAt: started.add(const Duration(minutes: 20)),
    plannedFocusSeconds: 1200,
    focusSeconds: completed ? 1200 : 600,
    restSeconds: 0,
    completed: completed,
    modeName: 'test',
    promptEvents: [...events, ...extraEvents],
    measurementContext: MeasurementContext(
      platform: AppPlatform.windows,
      appVersion: '0.2.0+2',
      plannedPromptOffsets: plannedOffsets,
      goalChecksEnabled: condition == StudyCondition.sparseChecks,
      minPromptIntervalSeconds: 600,
      maxPromptIntervalSeconds: 900,
      responseWindowSeconds: 20,
      studyAssignment: StudySessionAssignment(
        studyId: localFeasibilityStudyId,
        protocolVersion: localFeasibilityProtocolVersion,
        assignmentId: '$localFeasibilityStudyId:$index',
        sessionIndex: index,
        condition: condition,
        assignedAt: started.subtract(const Duration(milliseconds: 10)),
      ),
    ),
    outcomeReport: outcome,
  );
}
