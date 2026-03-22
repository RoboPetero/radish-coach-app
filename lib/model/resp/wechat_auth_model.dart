class WechatAuthModel {
  final String access_token;
  final int expires_in;
  final String refresh_token;
  final String openid;
  final String scope;
  final String unionid;
  final DateTime expires_at; // 计算过期时间点

  WechatAuthModel({
    required this.access_token,
    required this.expires_in,
    required this.refresh_token,
    required this.openid,
    required this.scope,
    required this.unionid,
  }) : expires_at = DateTime.now().add(Duration(seconds: expires_in));

  // 手动实现JSON解析
  factory WechatAuthModel.fromJson(Map<String, dynamic> json) {
    return WechatAuthModel(
      access_token: json['access_token'] as String,
      expires_in: json['expires_in'] as int,
      refresh_token: json['refresh_token'] as String,
      openid: json['openid'] as String,
      scope: json['scope'] as String,
      unionid: json['unionid'] as String,
    );
  }

  // 手动实现JSON序列化
  Map<String, dynamic> toJson() => {
    'access_token': access_token,
    'expires_in': expires_in,
    'refresh_token': refresh_token,
    'openid': openid,
    'scope': scope,
    'unionid': unionid,
  };
}