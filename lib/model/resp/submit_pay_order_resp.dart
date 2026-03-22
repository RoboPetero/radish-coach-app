class SubmitPayOrderResp {
  final int code;
  final SubmitPayOrderData? data;
  final String? msg;

  SubmitPayOrderResp({
    required this.code,
    this.data,
    required this.msg,
  });

  factory SubmitPayOrderResp.fromJson(Map<String, dynamic> jsonRes) {
    print("SubmitPayOrderResp ${jsonRes['data']}");
    return SubmitPayOrderResp(
      code: jsonRes['code'],
      data: jsonRes['data'] != null
          ? SubmitPayOrderData.fromJson(jsonRes['data'])
          : null,
      msg: jsonRes['msg'],
    );
  }
}

class SubmitPayOrderData {
  final int status;
  final String displayContent;
  final String? displayMode;

  SubmitPayOrderData({
    required this.status,
    required this.displayContent,
    required this.displayMode,
  });


  factory SubmitPayOrderData.fromJson(Map<String, dynamic> jsonRes) {
    print("SubmitPayOrderData ${jsonRes['displayMode']}");

    return SubmitPayOrderData(
      status: jsonRes['status'],
      displayContent: jsonRes['displayContent'],
      displayMode: jsonRes['displayMode'],
    );
  }
}