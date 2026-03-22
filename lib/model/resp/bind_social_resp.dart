class BindSocialResp {
  final int code;
  final String data;
  final String msg;

  BindSocialResp({
    required this.code,
    required this.data,
    required this.msg,
  });

  factory BindSocialResp.fromJson(Map<String, dynamic> json) {
    return BindSocialResp(
      code: json['code'] as int? ?? 0,
      data: json['data'] as String,
      msg: json['msg'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'code': code,
    'data': data,
    'msg': msg,
  };

  @override
  int get hashCode => code.hashCode ^ data.hashCode ^ msg.hashCode;

  @override
  String toString() => 'LoginResp(code: $code, data: $data, msg: $msg)';
}