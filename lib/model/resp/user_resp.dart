class UserResp {
  final int id;
  final String nickname;
  final String avatar;
  final String mobile;
  final int sex;
  final int point;
  final int experience;
  final Level level;
  final bool brokerageEnabled;

  UserResp({
    required this.id,
    required this.nickname,
    required this.avatar,
    required this.mobile,
    required this.sex,
    required this.point,
    required this.experience,
    required this.level,
    required this.brokerageEnabled,
  });

  // JSON 反序列化（带空值安全处理）
  factory UserResp.fromJson(Map<String, dynamic> jsonData) {
    Map<String, dynamic> json = jsonData['data'] ?? {};
    return UserResp(
      id: json['id'] as int? ?? 0,
      nickname: json['nickname'] as String? ?? '',
      avatar: json['avatar'] as String? ?? '',
      mobile: json['mobile'] as String? ?? '',
      sex: json['sex'] as int? ?? 0,
      point: json['point'] as int? ?? 0,
      experience: json['experience'] as int? ?? 0,
      level: Level.fromJson(json['level'] as Map<String, dynamic>? ?? {}),
      brokerageEnabled: json['brokerageEnabled'] as bool? ?? false,
    );
  }

  // JSON 序列化
  Map<String, dynamic> toJson() => {
        'id': id,
        'nickname': nickname,
        'avatar': avatar,
        'mobile': mobile,
        'sex': sex,
        'point': point,
        'experience': experience,
        'level': level.toJson(),
        'brokerageEnabled': brokerageEnabled,
      };

  // 复制更新
  UserResp copyWith({
    int? id,
    String? nickname,
    String? avatar,
    String? mobile,
    int? sex,
    int? point,
    int? experience,
    Level? level,
    bool? brokerageEnabled,
  }) {
    return UserResp(
      id: id ?? this.id,
      nickname: nickname ?? this.nickname,
      avatar: avatar ?? this.avatar,
      mobile: mobile ?? this.mobile,
      sex: sex ?? this.sex,
      point: point ?? this.point,
      experience: experience ?? this.experience,
      level: level ?? this.level,
      brokerageEnabled: brokerageEnabled ?? this.brokerageEnabled,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserResp &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          nickname == other.nickname &&
          avatar == other.avatar &&
          mobile == other.mobile &&
          sex == other.sex &&
          point == other.point &&
          experience == other.experience &&
          level == other.level &&
          brokerageEnabled == other.brokerageEnabled;

  @override
  int get hashCode =>
      id.hashCode ^
      nickname.hashCode ^
      avatar.hashCode ^
      mobile.hashCode ^
      sex.hashCode ^
      point.hashCode ^
      experience.hashCode ^
      level.hashCode ^
      brokerageEnabled.hashCode;

  @override
  String toString() {
    return 'UserResp(id: $id, nickname: $nickname, avatar: $avatar, '
        'mobile: $mobile, sex: $sex, point: $point, '
        'experience: $experience, level: $level, '
        'brokerageEnabled: $brokerageEnabled)';
  }
}

class Level {
  final int id;
  final String name;
  final int level;
  final String icon;

  Level({
    required this.id,
    required this.name,
    required this.level,
    required this.icon,
  });

  factory Level.fromJson(Map<String, dynamic> json) {
    return Level(
      id: json['id'] as int? ?? 0,
      name: json['name'] as String? ?? '',
      level: json['level'] as int? ?? 0,
      icon: json['icon'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'level': level,
        'icon': icon,
      };

  Level copyWith({
    int? id,
    String? name,
    int? level,
    String? icon,
  }) {
    return Level(
      id: id ?? this.id,
      name: name ?? this.name,
      level: level ?? this.level,
      icon: icon ?? this.icon,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Level &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          level == other.level &&
          icon == other.icon;

  @override
  int get hashCode => id.hashCode ^ name.hashCode ^ level.hashCode ^ icon.hashCode;

  @override
  String toString() {
    return 'Level(id: $id, name: $name, level: $level, icon: $icon)';
  }
}
