// {
// 	"resultStatus": 9000,
// 	"result": {
// 		"alipay_trade_app_pay_response": {
// 			"code": "10000",
// 			"msg": "Success",
// 			"app_id": "2021000148670501",
// 			"auth_app_id": "2021000148670501",
// 			"charset": "utf-8",
// 			"timestamp": "2025-05-16 14:20:08",
// 			"out_trade_no": "o202505111416371",
// 			"total_amount": "3000.00",
// 			"trade_no": "2025051622001423010505957797",
// 			"seller_id": "2088721067523003"
// 		},
// 		"sign": "uVJRSx7YktBqUn8AoRZZmNwAbi1Pu0CqxGB4NqLT1dsASEp01dNT4Jnd8Q9crVmJ36G9X3ZU6SaDwEFZVF+nzz6GeYhDdf2irAJzVBlIXFrlPCkQzdLP2Jfqx8EEmJRdgdMXBhXsaJjrw48yYkfNGWbdte/iX56Fl6ou2NTsTThBA5WNfhRz0MouWjbS6zY24fTDCfVOIFpX+GEXPyKu3vlv2vvxQ4XXkuV70tyNmB6oAVsr4VGQnTBqdDOpshI1lBFGf/wmAGQ0if72PNt77IpybB2U628y+hxSI8d0ddRqSbGRuIJBzopsCWTVvTWq6NneYXxueN71RlCE1Jkx3w==",
// 		"sign_type": "RSA2"
// 	},
// 	"memo": "",
// 	"extendInfo": {
// 		"doNotExit": true,
// 		"isDisplayResult": true
// 	}
// }
class AliPayOrder {
  final String code;
  final String msg;
  final String? outTradeNo;
  final String? tradeNo;
  final String? subMsg;

  AliPayOrder({
    required this.code,
    required this.msg,
    required this.outTradeNo,
    required this.tradeNo,
    required this.subMsg,
  });

  factory AliPayOrder.fromJson(Map<String, dynamic> json) {
    return AliPayOrder(
      code: json['code'],
      msg: json['msg'],
      outTradeNo: json['out_trade_no'],
      tradeNo: json['trade_no'],
      subMsg: json['sub_msg']);
  }

  @override
  String toString() {
    return "code = $code, msg = $msg, out_trade_no = $outTradeNo, "
        "tradeNo = $tradeNo, subMsg = $subMsg";
  }
}

class AlipayResponse {
  final String resultStatus;
  final AliPayOrder? result;
  final String memo;

  AlipayResponse({
    required this.resultStatus,
    this.result,
    required this.memo,
  });

  factory AlipayResponse.fromJson(Map<dynamic, dynamic> json) {
    print("AlipayResponse $json");
    return AlipayResponse(
      resultStatus: json['resultStatus'],
      result: json['alipay_trade_app_pay_response']?.let((map) => AliPayOrder.fromJson(map)),
      memo: json['memo'],
    );
  }
  @override
  String toString() {
    return result.toString();
  }
}

class AlipayExtendInfo {
  bool doNotExit = true;
  bool isDisplayResult = true;


  AlipayExtendInfo({
    required this.doNotExit,
    required this.isDisplayResult,
  });

  factory AlipayExtendInfo.fromJson(Map<String, dynamic> json) {
    return AlipayExtendInfo(
      doNotExit: json['doNotExit'],
      isDisplayResult: json['isDisplayResult'],
    );
  }
}