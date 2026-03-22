import 'dart:convert';

import 'package:radish_coach_app/features/workout_plan/domain/models/workout_plan.dart';

class WorkoutPlanParser {
  const WorkoutPlanParser._();

  static const String workoutPlanBotId = '7614824811906596905';

  static final RegExp _planTagPattern =
      RegExp(r'\[PLAN\](.*?)\[/PLAN\]', dotAll: true, caseSensitive: false);

  static bool isWorkoutPlanBot(String? botId) =>
      (botId ?? '').trim() == workoutPlanBotId;

  static WorkoutPlan? tryParse(String message) {
    final Match? match = _planTagPattern.firstMatch(message);
    if (match == null) return null;
    final String? jsonStr = match.group(1)?.trim();
    if (jsonStr == null || jsonStr.isEmpty) return null;
    final List<String> candidates = <String>[
      jsonStr,
      jsonStr.replaceAll(r'\"', '"'),
      jsonStr
          .replaceAll(r'\r', '\r')
          .replaceAll(r'\n', '\n')
          .replaceAll(r'\t', '\t')
          .replaceAll(r'\"', '"'),
    ];
    final Set<String> visited = <String>{};
    for (final String candidate in candidates) {
      final String normalized = candidate.trim();
      if (normalized.isEmpty || !visited.add(normalized)) {
        continue;
      }
      try {
        final dynamic decoded = json.decode(normalized);
        if (decoded is! Map<String, dynamic>) continue;
        final plan = WorkoutPlan.fromJson(decoded);
        if (plan.sessions.isEmpty) continue;
        return plan;
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  static String stripPlanTags(String message) =>
      message.replaceAll(_planTagPattern, '').trim();
}
