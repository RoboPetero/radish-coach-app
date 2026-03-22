import 'package:flutter/services.dart';
import 'package:radish_coach_app/features/realtime_coach/application/realtime_coach_engine.dart';

enum RealtimeCoachRulePreference {
  lenient,
  strict,
}

class RealtimeCoachPriorityRuleBook {
  RealtimeCoachPriorityRuleBook._();

  static final RealtimeCoachPriorityRuleBook instance =
      RealtimeCoachPriorityRuleBook._();

  static const Map<RealtimeCoachRulePreference, String> _assetPaths =
      <RealtimeCoachRulePreference, String>{
    RealtimeCoachRulePreference.lenient:
        'assets/realtime_rules/movement_angle_ranges.tsv',
    RealtimeCoachRulePreference.strict:
        'assets/realtime_rules/movement_angle_ranges_strict.tsv',
  };

  bool _loaded = false;
  final Map<RealtimeCoachRulePreference, Map<String, List<RealtimeCoachPriorityRule>>>
      _rulesByActionByPreference =
      <RealtimeCoachRulePreference, Map<String, List<RealtimeCoachPriorityRule>>>{
    RealtimeCoachRulePreference.lenient:
        <String, List<RealtimeCoachPriorityRule>>{},
    RealtimeCoachRulePreference.strict:
        <String, List<RealtimeCoachPriorityRule>>{},
  };

  Future<void> ensureLoaded() async {
    if (_loaded) {
      return;
    }
    for (final entry in _assetPaths.entries) {
      final raw = await rootBundle.loadString(entry.value);
      _parse(
        raw: raw,
        target: _rulesByActionByPreference[entry.key]!,
      );
    }
    _loaded = true;
  }

  List<RealtimeCoachPriorityRule> rulesForAction(
    String? actionName, {
    RealtimeCoachRulePreference preference = RealtimeCoachRulePreference.lenient,
  }) {
    final key = _normalizeActionName(actionName ?? '');
    if (key.isEmpty) {
      return const <RealtimeCoachPriorityRule>[];
    }
    final scoped = _rulesByActionByPreference[preference] ??
        const <String, List<RealtimeCoachPriorityRule>>{};
    final exact = scoped[key];
    if (exact != null && exact.isNotEmpty) {
      return List<RealtimeCoachPriorityRule>.from(exact);
    }
    final fuzzyCandidates =
        scoped.entries
            .where((entry) => entry.key.contains(key) || key.contains(entry.key))
            .toList();
    if (fuzzyCandidates.isNotEmpty) {
      fuzzyCandidates.sort((a, b) {
        final aDistance = (a.key.length - key.length).abs();
        final bDistance = (b.key.length - key.length).abs();
        if (aDistance != bDistance) {
          return aDistance.compareTo(bDistance);
        }
        return b.key.length.compareTo(a.key.length);
      });
      return List<RealtimeCoachPriorityRule>.from(fuzzyCandidates.first.value);
    }
    return List<RealtimeCoachPriorityRule>.from(
      const <RealtimeCoachPriorityRule>[],
    );
  }

  void _parse({
    required String raw,
    required Map<String, List<RealtimeCoachPriorityRule>> target,
  }) {
    target.clear();
    final lines = raw.split(RegExp(r'\r?\n'));
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('针对肌群')) {
        continue;
      }
      final columns = line.split('\t');
      if (columns.length < 9) {
        continue;
      }

      final actionName = columns[2].trim();
      final angleName = columns[3].trim();
      final startMin = double.tryParse(columns[4].trim());
      final startMax = double.tryParse(columns[5].trim());
      final endMin = double.tryParse(columns[6].trim());
      final endMax = double.tryParse(columns[7].trim());
      final priority = int.tryParse(columns[8].trim());
      if (actionName.isEmpty ||
          angleName.isEmpty ||
          startMin == null ||
          startMax == null ||
          endMin == null ||
          endMax == null ||
          priority == null) {
        continue;
      }

      final rule = RealtimeCoachPriorityRule(
        actionName: actionName,
        angleName: angleName,
        startMin: startMin,
        startMax: startMax,
        endMin: endMin,
        endMax: endMax,
        priority: priority,
      );
      final key = _normalizeActionName(actionName);
      target.putIfAbsent(key, () => <RealtimeCoachPriorityRule>[]).add(rule);
    }
  }

  String _normalizeActionName(String value) {
    return value
        .replaceAll(RegExp(r'[^0-9A-Za-z\u4E00-\u9FFF]+'), '')
        .trim();
  }
}
