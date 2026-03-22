class LoginResp {
  final int code;
  final LoginData data;
  final String msg;

  LoginResp({
    required this.code,
    required this.data,
    required this.msg,
  });

  factory LoginResp.fromJson(Map<String, dynamic> json) {
    return LoginResp(
      code: json['code'] as int? ?? 0,
      data: LoginData.fromJson(json['data'] as Map<String, dynamic>? ?? {}),
      msg: json['msg'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'code': code,
    'data': data.toJson(),
    'msg': msg,
  };

  LoginResp copyWith({
    int? code,
    LoginData? data,
    String? msg,
  }) {
    return LoginResp(
      code: code ?? this.code,
      data: data ?? this.data,
      msg: msg ?? this.msg,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is LoginResp &&
              runtimeType == other.runtimeType &&
              code == other.code &&
              data == other.data &&
              msg == other.msg;

  @override
  int get hashCode => code.hashCode ^ data.hashCode ^ msg.hashCode;

  @override
  String toString() => 'LoginResp(code: $code, data: $data, msg: $msg)';
}

class LoginData {
  final int userId;
  final String accessToken;
  final String refreshToken;
  final String expiresTime;
  final String openid;

  LoginData({
    required this.userId,
    required this.accessToken,
    required this.refreshToken,
    required this.expiresTime,
    required this.openid,
  });

  factory LoginData.fromJson(Map<String, dynamic> json) {
    return LoginData(
      userId: json['userId'] as int? ?? 0,
      accessToken: json['accessToken'] as String? ?? '',
      refreshToken: json['refreshToken'] as String? ?? '',
      expiresTime: json['expiresTime'].toString() as String? ?? '',
      openid: json['openid'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'expiresTime': expiresTime,
    'openid': openid,
  };

  LoginData copyWith({
    int? userId,
    String? accessToken,
    String? refreshToken,
    DateTime? expiresTime,
    String? openid,
  }) {
    return LoginData(
      userId: userId ?? this.userId,
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      expiresTime: this.expiresTime,
      openid: openid ?? this.openid,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is LoginData &&
              runtimeType == other.runtimeType &&
              userId == other.userId &&
              accessToken == other.accessToken &&
              refreshToken == other.refreshToken &&
              expiresTime == other.expiresTime &&
              openid == other.openid;

  @override
  int get hashCode =>
      userId.hashCode ^
      accessToken.hashCode ^
      refreshToken.hashCode ^
      expiresTime.hashCode ^
      openid.hashCode;

  @override
  String toString() {
    return 'LoginData(userId: $userId, accessToken: $accessToken, '
        'refreshToken: $refreshToken, expiresTime: $expiresTime, '
        'openid: $openid)';
  }
}