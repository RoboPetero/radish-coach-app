import 'dart:math';

class TraceId {
  static final Random _random = Random();

  static String newId({String prefix = 'trace'}) {
    final now = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
    final randomA = _random.nextInt(0x7fffffff).toRadixString(16).padLeft(8, '0');
    final randomB = _random.nextInt(0x7fffffff).toRadixString(16).padLeft(8, '0');
    return '$prefix-$now-$randomA$randomB';
  }
}
