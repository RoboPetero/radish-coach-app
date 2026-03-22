class UpdateUserReq {
  String _nickname;
  String _avatar;

  UpdateUserReq({
    required String nickname,
    String avatar = '',
  })  : _nickname = nickname,
        _avatar = avatar;

  // Getters
  String get nickname => _nickname;
  String get avatar => _avatar;

  // Setters
  set nickname(String value) => _nickname = value;
  set avatar(String value) => _avatar = value;

  // JSON 序列化
  Map<String, dynamic> toJson() => {
        'nickname': _nickname,
        'avatar': _avatar,
      };

  // JSON 反序列化
  factory UpdateUserReq.fromJson(Map<String, dynamic> json) => UpdateUserReq(
        nickname: json['nickname'] ?? '',
        avatar: json['avatar'] ?? '',
      );

  // 复制并修改
  UpdateUserReq copyWith({
    String? nickname,
    String? phoneNumber,
    String? wechat,
    String? avatar,
  }) {
    return UpdateUserReq(
      nickname: nickname ?? this._nickname,
      avatar: avatar ?? this._avatar,
    );
  }

  // 相等性比较
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UpdateUserReq &&
          runtimeType == other.runtimeType &&
          _nickname == other._nickname &&
          _avatar == other._avatar;

  @override
  int get hashCode => _nickname.hashCode  ^ _avatar.hashCode;

  @override
  String toString() =>
      'UpdateUserReq(nickname: $_nickname, avatar: $_avatar)';
}
