import 'package:flutter/foundation.dart';
import 'package:radish_coach_app/features/voice/application/services/voice_input_session_orchestrator.dart';

class VoiceInputUiState {
  final bool isRecording;
  final bool isWaitingRecognize;
  final String resultText;
  final double voiceLevel;

  const VoiceInputUiState({
    required this.isRecording,
    required this.isWaitingRecognize,
    required this.resultText,
    required this.voiceLevel,
  });

  const VoiceInputUiState.initial()
      : this(
          isRecording: false,
          isWaitingRecognize: false,
          resultText: '',
          voiceLevel: 0,
        );

  VoiceInputUiState copyWith({
    bool? isRecording,
    bool? isWaitingRecognize,
    String? resultText,
    double? voiceLevel,
  }) {
    return VoiceInputUiState(
      isRecording: isRecording ?? this.isRecording,
      isWaitingRecognize: isWaitingRecognize ?? this.isWaitingRecognize,
      resultText: resultText ?? this.resultText,
      voiceLevel: voiceLevel ?? this.voiceLevel,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is VoiceInputUiState &&
        other.isRecording == isRecording &&
        other.isWaitingRecognize == isWaitingRecognize &&
        other.resultText == resultText &&
        other.voiceLevel == voiceLevel;
  }

  @override
  int get hashCode {
    return Object.hash(
      isRecording,
      isWaitingRecognize,
      resultText,
      voiceLevel,
    );
  }

  String get statusTitle {
    if (isRecording) return '识别语音输入中...';
    if (isWaitingRecognize) return '正在识别，请稍候...';
    return '识别语音输入中...';
  }

  String get resultDisplayText {
    if (resultText.isNotEmpty) return resultText;
    if (isRecording) return '正在聆听...';
    if (isWaitingRecognize) return '正在生成识别文字...';
    return '点击麦克风开始说话';
  }
}

class VoiceInputUiViewModel extends ChangeNotifier {
  VoiceInputUiState _state = const VoiceInputUiState.initial();

  VoiceInputUiState get state => _state;

  void resetForStart() {
    _setState(
      _state.copyWith(
        resultText: '',
        voiceLevel: 0,
      ),
    );
  }

  void applyStage(VoiceInputSessionStage stage) {
    switch (stage) {
      case VoiceInputSessionStage.recording:
        _setState(
          _state.copyWith(
            isRecording: true,
            isWaitingRecognize: false,
          ),
        );
        return;
      case VoiceInputSessionStage.recognizing:
        _setState(
          _state.copyWith(
            isRecording: false,
            isWaitingRecognize: true,
            voiceLevel: 0,
          ),
        );
        return;
      case VoiceInputSessionStage.idle:
        _setState(
          _state.copyWith(
            isRecording: false,
            isWaitingRecognize: false,
            voiceLevel: 0,
          ),
        );
        return;
    }
  }

  void applyResult(String text) {
    _setState(_state.copyWith(resultText: text));
  }

  void applyVolume(double level) {
    final smoothed = ((_state.voiceLevel * 0.45) + (level * 0.55)).clamp(0.0, 1.0);
    _setState(_state.copyWith(voiceLevel: smoothed.toDouble()));
  }

  void _setState(VoiceInputUiState next) {
    if (_state == next) return;
    _state = next;
    notifyListeners();
  }
}
