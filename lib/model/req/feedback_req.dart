class FeedbackReq {
  int? id;
  String userId;
  String phone;
  String content;
  int status;

  FeedbackReq({
    this.id,
    required this.userId,
    required this.phone,
    required this.content,
    required this.status,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'phone': phone,
      'content': content,
      'status': status,
    };
  }
}