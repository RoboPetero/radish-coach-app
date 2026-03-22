import 'dart:convert';
import 'dart:io';

void main() {
  final path = 'assets/lottie/ai_robo.json';
  final file = File(path);
  final raw = file.readAsStringSync();
  final data = json.decode(raw) as Map<String, dynamic>;

  final hideNames = <String>{
    'NO Outlines',
    'ALERT  Outlines',
    'JUMP  Outlines',
    'THINKING   Outlines',
    'YES   \t\t   Outlines',
    'THINK',
    'JUMP',
    'ALERT',
    'NO',
    'YES',
  };

  final layers = data['layers'] as List<dynamic>;
  var count = 0;
  for (final layer in layers) {
    final nm = (layer['nm'] as String).trim();
    if (hideNames.map((n) => n.trim()).contains(nm)) {
      layer['hd'] = true;
      count++;
    }
  }

  file.writeAsStringSync(json.encode(data));
  print('hidden=$count');
  print('size=${file.lengthSync()}');
  for (var i = 0; i < layers.length; i++) {
    final l = layers[i] as Map<String, dynamic>;
    print('  [$i] nm=${(l['nm'] as String).trim()} hd=${l['hd'] ?? false}');
  }
}
