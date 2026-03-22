import 'package:flutter_test/flutter_test.dart';
import 'package:radish_coach_app/features/voice/presentation/mappers/voice_input_error_ui_mapper.dart';

void main() {
  final mapper = VoiceInputErrorUiMapper();

  test('silences empty error message', () {
    final model = mapper.map('   ');
    expect(model.shouldSilence, isTrue);
    expect(model.shouldShowDialog, isFalse);
  });

  test('silences no-audio error message', () {
    final model = mapper.map('未检测到音频数据');
    expect(model.shouldSilence, isTrue);
    expect(model.shouldShowDialog, isFalse);
  });

  test('maps unknown error to generic dialog', () {
    final model = mapper.map('腾讯云识别服务异常');
    expect(model.shouldSilence, isFalse);
    expect(model.shouldShowDialog, isTrue);
    expect(model.dialogMessage, '语音识别失败，请重新尝试');
  });
}
