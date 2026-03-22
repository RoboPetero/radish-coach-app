import 'package:radish_coach_app/features/voice/domain/repositories/asr_session_repository.dart';
import 'package:radish_coach_app/pages/chat/one_sentence_asr_controller.dart';

class AsrSessionRepositoryImpl implements AsrSessionRepository {
  final MyOneSentenceASRController _controller;

  AsrSessionRepositoryImpl({
    MyOneSentenceASRController? controller,
  }) : _controller = controller ?? MyOneSentenceASRController();

  @override
  Future<void> init() => _controller.init();

  @override
  void bindCallbacks({
    AsrResultCallback? onResult,
    AsrErrorCallback? onError,
    AsrVolumeCallback? onVolumeLevel,
  }) {
    _controller.onResult = onResult;
    _controller.onError = onError;
    _controller.onVolumeLevel = onVolumeLevel;
  }

  @override
  Future<void> start() => _controller.start();

  @override
  Future<void> stopAndRecognize() => _controller.stopAndRecognize();

  @override
  bool isRecording() => _controller.isRecording();

  @override
  Future<void> dispose() => _controller.dispose();
}
