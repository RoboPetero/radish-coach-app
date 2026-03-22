class SubmitPayOrderReq {
  final String id;
  final String channelCode;
  final Map<String, dynamic> channelExtras;

  SubmitPayOrderReq({
    required this.id,
    required this.channelCode,
    this.channelExtras = const {},
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'channelCode': channelCode,
      'channelExtras': channelExtras,
    };
  }
}