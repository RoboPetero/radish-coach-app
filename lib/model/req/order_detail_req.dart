class OrderDetailReq {
  int orderId;
  bool sync;
  OrderDetailReq({required this.orderId, required this.sync});
  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['id'] = orderId;
    data['sync'] = sync;
    return data;
  }
}