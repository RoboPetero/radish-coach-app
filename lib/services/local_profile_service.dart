import 'package:xjj_app_base/xjj_app_base.dart';

class LocalProfileData {
  static const Object _unset = Object();

  const LocalProfileData({
    required this.gender,
    required this.heightCm,
    required this.ageY,
    required this.weightKg,
    required this.bodyFatPercent,
    required this.trainingExperience,
    required this.trainingIntensity,
    required this.injuries,
  });

  final String gender;
  final int? heightCm;
  final int? ageY;
  final int weightKg;
  final int? bodyFatPercent;
  final String trainingExperience;
  final String trainingIntensity;
  final List<String> injuries;

  factory LocalProfileData.defaults() {
    return const LocalProfileData(
      gender: '男',
      heightCm: null,
      ageY: null,
      weightKg: 60,
      bodyFatPercent: null,
      trainingExperience: '',
      trainingIntensity: '中重量',
      injuries: <String>[],
    );
  }

  LocalProfileData copyWith({
    String? gender,
    Object? heightCm = _unset,
    Object? ageY = _unset,
    int? weightKg,
    Object? bodyFatPercent = _unset,
    String? trainingExperience,
    String? trainingIntensity,
    List<String>? injuries,
  }) {
    return LocalProfileData(
      gender: gender ?? this.gender,
      heightCm: identical(heightCm, _unset) ? this.heightCm : heightCm as int?,
      ageY: identical(ageY, _unset) ? this.ageY : ageY as int?,
      weightKg: weightKg ?? this.weightKg,
      bodyFatPercent: identical(bodyFatPercent, _unset)
          ? this.bodyFatPercent
          : bodyFatPercent as int?,
      trainingExperience: trainingExperience ?? this.trainingExperience,
      trainingIntensity: trainingIntensity ?? this.trainingIntensity,
      injuries: injuries ?? this.injuries,
    );
  }
}

class LocalProfileService {
  const LocalProfileService._();

  static const List<String> genderOptions = <String>['男', '女'];
  static const List<String> trainingIntensityOptions = <String>[
    '轻重量',
    '中重量',
    '大重量',
  ];
  static const List<String> trainingExperienceOptions = <String>[
    '新人（不到1年）',
    '熟练（1年以上）',
  ];
  static const List<String> injuryOptions = <String>[
    '颈椎',
    '后背',
    '腰椎',
    '骨盆',
    '膝盖',
    '脚踝',
    '手腕',
    '手臂',
  ];

  static const String sportGenderKey = 'sport_info_gender';
  static const String sportHeightCmKey = 'sport_info_height_cm';
  static const String sportAgeYKey = 'sport_info_age_y';
  static const String sportWeightKgKey = 'sport_info_weight_kg';
  static const String sportBodyFatPercentKey = 'sport_info_body_fat_percent';
  static const String sportTrainingExperienceKey =
      'sport_info_training_experience';
  static const String sportTrainingIntensityKey =
      'sport_info_training_intensity';
  static const String sportInjuriesKey = 'sport_info_injuries';
  static const String initialProfileSetupSeenKey = 'initial_profile_setup_seen';

  static Future<LocalProfileData> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final LocalProfileData defaults = LocalProfileData.defaults();
    return LocalProfileData(
      gender: normalizeGender(
        prefs.getString(sportGenderKey) ?? defaults.gender,
      ),
      heightCm: normalizeOptionalInt(
        prefs.getInt(sportHeightCmKey),
        min: 120,
        max: 220,
      ),
      ageY: normalizeOptionalInt(
        prefs.getInt(sportAgeYKey),
        min: 10,
        max: 100,
      ),
      weightKg: normalizeInt(
        prefs.getInt(sportWeightKgKey),
        min: 30,
        max: 200,
        defaultValue: defaults.weightKg,
      ),
      bodyFatPercent: normalizeOptionalInt(
        prefs.getInt(sportBodyFatPercentKey),
        min: 3,
        max: 60,
      ),
      trainingExperience: normalizeTrainingExperience(
        prefs.getString(sportTrainingExperienceKey),
      ),
      trainingIntensity: normalizeTrainingIntensity(
        prefs.getString(sportTrainingIntensityKey) ??
            defaults.trainingIntensity,
      ),
      injuries: normalizeInjuries(
        prefs.getStringList(sportInjuriesKey) ?? defaults.injuries,
      ),
    );
  }

  static Future<void> save(LocalProfileData data) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(sportGenderKey, normalizeGender(data.gender));

    await _setOptionalInt(
      prefs,
      sportHeightCmKey,
      normalizeOptionalInt(data.heightCm, min: 120, max: 220),
    );
    await _setOptionalInt(
      prefs,
      sportAgeYKey,
      normalizeOptionalInt(data.ageY, min: 10, max: 100),
    );
    await prefs.setInt(
      sportWeightKgKey,
      normalizeInt(data.weightKg, min: 30, max: 200, defaultValue: 60),
    );
    await _setOptionalInt(
      prefs,
      sportBodyFatPercentKey,
      normalizeOptionalInt(data.bodyFatPercent, min: 3, max: 60),
    );

    final String normalizedTrainingExperience =
        normalizeTrainingExperience(data.trainingExperience);
    if (normalizedTrainingExperience.isEmpty) {
      await prefs.remove(sportTrainingExperienceKey);
    } else {
      await prefs.setString(
        sportTrainingExperienceKey,
        normalizedTrainingExperience,
      );
    }

    await prefs.setString(
      sportTrainingIntensityKey,
      normalizeTrainingIntensity(data.trainingIntensity),
    );
    await prefs.setStringList(
      sportInjuriesKey,
      normalizeInjuries(data.injuries),
    );
  }

  static Future<bool> shouldShowInitialSetup() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return !(prefs.getBool(initialProfileSetupSeenKey) ?? false);
  }

  static Future<void> markInitialSetupSeen() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(initialProfileSetupSeenKey, true);
  }

  static String normalizeGender(String raw) {
    final String value = raw.trim();
    if (genderOptions.contains(value)) {
      return value;
    }
    return genderOptions.first;
  }

  static String normalizeTrainingIntensity(String raw) {
    final String value = raw.trim().toLowerCase();
    switch (value) {
      case '轻重量':
      case 'light':
        return trainingIntensityOptions[0];
      case '中重量':
      case 'medium':
        return trainingIntensityOptions[1];
      case '大重量':
      case 'heavy':
        return trainingIntensityOptions[2];
      default:
        return trainingIntensityOptions[1];
    }
  }

  static String normalizeTrainingExperience(String? raw) {
    final String value = (raw ?? '').trim();
    if (value.isEmpty) {
      return '';
    }
    if (trainingExperienceOptions.contains(value)) {
      return value;
    }
    if (value.contains('新人') ||
        value.contains('入门') ||
        value.contains('不到1年') ||
        value.contains('不到一年') ||
        value.contains('不到半年') ||
        value.contains('小白')) {
      return trainingExperienceOptions.first;
    }
    if (value.contains('熟练') ||
        value.contains('2年') ||
        value.contains('多年') ||
        value.contains('1年以上') ||
        value.contains('1年左右') ||
        value.contains('一年以上') ||
        value.contains('一年左右')) {
      return trainingExperienceOptions.last;
    }
    return '';
  }

  static int normalizeInt(
    int? raw, {
    required int min,
    required int max,
    required int defaultValue,
  }) {
    final int value = raw ?? defaultValue;
    if (value < min) {
      return min;
    }
    if (value > max) {
      return max;
    }
    return value;
  }

  static int? normalizeOptionalInt(
    int? raw, {
    required int min,
    required int max,
  }) {
    if (raw == null) {
      return null;
    }
    if (raw < min) {
      return min;
    }
    if (raw > max) {
      return max;
    }
    return raw;
  }

  static List<String> normalizeInjuries(List<String>? raw) {
    final Set<String> source = (raw ?? const <String>[]).toSet();
    return injuryOptions
        .where((String item) => source.contains(item))
        .toList(growable: false);
  }

  static String formatInjuries(List<String> injuries) {
    final List<String> normalized = normalizeInjuries(injuries);
    if (normalized.isEmpty) {
      return '无';
    }
    return normalized.join('、');
  }

  static String buildPlannerIntroPrompt(LocalProfileData profile) {
    final List<String> fields = <String>[
      '性别${profile.gender}',
      '体重${profile.weightKg}kg',
    ];
    if (profile.ageY != null) {
      fields.add('年龄${profile.ageY}岁');
    }
    if (profile.heightCm != null) {
      fields.add('身高${profile.heightCm}cm');
    }
    if (profile.bodyFatPercent != null) {
      fields.add('体脂率${profile.bodyFatPercent}%');
    }
    if (profile.trainingExperience.trim().isNotEmpty) {
      fields.add('训练经验${profile.trainingExperience}');
    }
    fields.add('关节伤病情况：${formatInjuries(profile.injuries)}');
    return '我的基础信息如下：${fields.join('，')}。请给我制定一份合适的入门训练计划。';
  }

  static Future<void> _setOptionalInt(
    SharedPreferences prefs,
    String key,
    int? value,
  ) async {
    if (value == null) {
      await prefs.remove(key);
      return;
    }
    await prefs.setInt(key, value);
  }
}
