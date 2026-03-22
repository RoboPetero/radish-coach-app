abstract class AlipayPaymentGateway {
  Future<bool> isInstalled();

  Future<Map<String, dynamic>> pay(String payString);
}
