import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:radish_coach_app/config/asset_config.dart';

enum TrainingIntensity {
  light('轻重量'),
  medium('中重量'),
  heavy('大重量');

  const TrainingIntensity(this.label);

  final String label;

  static TrainingIntensity fromValue(String value) {
    final normalized = value.trim().toLowerCase();
    switch (normalized) {
      case '轻重量':
      case 'light':
        return TrainingIntensity.light;
      case '中重量':
      case 'medium':
        return TrainingIntensity.medium;
      case '大重量':
      case 'heavy':
        return TrainingIntensity.heavy;
      default:
        throw ArgumentError('不支持的训练强度: $value');
    }
  }
}

class UserFitnessProfile {
  const UserFitnessProfile({
    required this.gender,
    required this.heightCm,
    required this.ageY,
    required this.weightKg,
    required this.bodyFatPercent,
    required this.trainingIntensity,
  });

  final String gender;
  final int heightCm;
  final int ageY;
  final double weightKg;
  final double bodyFatPercent;
  final TrainingIntensity trainingIntensity;

  factory UserFitnessProfile.fromJson(Map<String, dynamic> json) {
    return UserFitnessProfile(
      gender: (json['gender'] ?? '').toString(),
      heightCm: _toInt(json['heightCm']),
      ageY: _toInt(json['ageY']),
      weightKg: _toDouble(json['weightKg']),
      bodyFatPercent: _toDouble(json['bodyFatPercent']),
      trainingIntensity: TrainingIntensity.fromValue(
          (json['trainingIntensity'] ?? '').toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'gender': gender,
      'heightCm': heightCm,
      'ageY': ageY,
      'weightKg': weightKg,
      'bodyFatPercent': bodyFatPercent,
      'trainingIntensity': trainingIntensity.label,
    };
  }

  static int _toInt(dynamic value) {
    if (value is int) {
      return value;
    }
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static double _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class GymMetAction {
  const GymMetAction({
    required this.id,
    required this.actionName,
    required this.targetMuscleGroup,
    required this.equipment,
    required this.lightMet,
    required this.mediumMet,
    required this.heavyMet,
  });

  final int id;
  final String actionName;
  final String targetMuscleGroup;
  final String equipment;
  final double lightMet;
  final double mediumMet;
  final double heavyMet;

  static final RegExp _rowPattern = RegExp(
    r'^(\d+)\s+(.+?)\s+(\S+)\s+(\S+)\s+(\d+(?:\.\d+)?)\s+(\d+(?:\.\d+)?)\s+(\d+(?:\.\d+)?)$',
  );

  factory GymMetAction.fromLegacyRow(String row) {
    final match = _rowPattern.firstMatch(row.trim());
    if (match == null) {
      throw FormatException('无法解析 GymMet 行: $row');
    }

    return GymMetAction(
      id: int.parse(match.group(1)!),
      actionName: match.group(2)!,
      targetMuscleGroup: match.group(3)!,
      equipment: match.group(4)!,
      lightMet: double.parse(match.group(5)!),
      mediumMet: double.parse(match.group(6)!),
      heavyMet: double.parse(match.group(7)!),
    );
  }

  double metByIntensity(TrainingIntensity intensity) {
    switch (intensity) {
      case TrainingIntensity.light:
        return lightMet;
      case TrainingIntensity.medium:
        return mediumMet;
      case TrainingIntensity.heavy:
        return heavyMet;
    }
  }
}

class GymMetDataset {
  const GymMetDataset({
    required this.columns,
    required this.actions,
  });

  final List<String> columns;
  final List<GymMetAction> actions;
  static const String defaultAssetPath = AssetConfig.gymMetData;

  static Future<GymMetDataset> loadFromAsset([
    String assetPath = defaultAssetPath,
  ]) async {
    final rawJson = await rootBundle.loadString(assetPath);
    return GymMetDataset.fromJsonString(rawJson);
  }

  factory GymMetDataset.fromJsonString(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('GymMet 数据必须是 JSON 对象');
    }
    return GymMetDataset.fromJson(decoded);
  }

  factory GymMetDataset.fromJson(Map<String, dynamic> json) {
    final columns = (json['columns'] as List<dynamic>? ?? const <dynamic>[])
        .map((item) => item.toString())
        .toList(growable: false);

    final rows = (json['rows'] as List<dynamic>? ?? const <dynamic>[])
        .map((item) => item.toString())
        .where((item) => item.trim().isNotEmpty)
        .toList(growable: false);

    final actions =
        rows.map(GymMetAction.fromLegacyRow).toList(growable: false);

    return GymMetDataset(columns: columns, actions: actions);
  }

  GymMetAction? findActionByName(String actionName) {
    if (actionName.trim().isEmpty) {
      return null;
    }

    final normalizedTarget = _normalizeActionName(actionName);

    for (final action in actions) {
      final normalizedCurrent = _normalizeActionName(action.actionName);
      if (normalizedCurrent == normalizedTarget) {
        return action;
      }
    }

    for (final action in actions) {
      final normalizedCurrent = _normalizeActionName(action.actionName);
      if (normalizedCurrent.startsWith(normalizedTarget) ||
          normalizedTarget.startsWith(normalizedCurrent)) {
        return action;
      }
    }
    return null;
  }

  static String _normalizeActionName(String value) {
    final withoutBracketText = value
        .replaceAll(RegExp(r'（[^）]*）'), '')
        .replaceAll(RegExp(r'\([^)]*\)'), '');

    return withoutBracketText.replaceAll(RegExp(r'[\s\-_]'), '').trim();
  }
}

class WorkoutCalorieUtil {
  const WorkoutCalorieUtil._();

  static double calculateByMet({
    required double met,
    required double weightKg,
    required int durationSeconds,
  }) {
    if (met <= 0 || weightKg <= 0 || durationSeconds <= 0) {
      return 0;
    }

    final durationHours = durationSeconds / 3600.0;
    return met * weightKg * durationHours;
  }

  static double? calculateByAction({
    required GymMetDataset dataset,
    required String actionName,
    required UserFitnessProfile profile,
    required int durationSeconds,
  }) {
    final action = dataset.findActionByName(actionName);
    if (action == null) {
      return null;
    }

    return calculateByMet(
      met: action.metByIntensity(profile.trainingIntensity),
      weightKg: profile.weightKg,
      durationSeconds: durationSeconds,
    );
  }
}
