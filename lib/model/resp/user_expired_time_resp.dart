class UserExpiredTimeResp {
  final int code;
  final UserExpiredTimeData? data;
  final String? msg;

  UserExpiredTimeResp({
    required this.code,
    this.data,
    required this.msg,
  });

  factory UserExpiredTimeResp.fromJson(Map<String, dynamic> jsonRes) {
    return UserExpiredTimeResp(
      code: jsonRes['code'] ?? 0,
      data: UserExpiredTimeData.fromJson(jsonRes['data'] ?? {}),
      msg: jsonRes['msg'] ?? "",
    );
  }
}

class UserExpiredTimeData {
  final String userEndTime;
  final String userDayNumb;

  UserExpiredTimeData({
    required this.userEndTime,
    required this.userDayNumb,
  });

  factory UserExpiredTimeData.fromJson(Map<String, dynamic> jsonRes) {
    return UserExpiredTimeData(
      userEndTime: jsonRes['userEndTime'] ?? "",
      userDayNumb: jsonRes['userDayNumb'] ?? "",
    );
  }
}