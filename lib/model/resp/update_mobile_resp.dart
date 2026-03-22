class UpdateMobileResp {
  final int code;
  final bool data;
  final String msg;

  UpdateMobileResp({
    required this.code,
    required this.data,
    required this.msg,
  });

  factory UpdateMobileResp.fromJson(Map<String, dynamic> json) {
    return UpdateMobileResp(
      code: json['code'] as int? ?? 0,
      data: json['data'] as bool? ?? false,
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