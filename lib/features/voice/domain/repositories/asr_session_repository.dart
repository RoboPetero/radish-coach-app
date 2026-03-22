typedef AsrResultCallback = void Function(String text);
typedef AsrErrorCallback = void Function(String error);
typedef AsrVolumeCallback = void Function(double level);

abstract class AsrSessionRepository {
  Future<void> init();

  void bindCallbacks({
    AsrResultCallback? onResult,
    AsrErrorCallback? onError,
    AsrVolumeCallback? onVolumeLevel,
  });

  Future<void> start();

  Future<void> stopAndRecognize();

  bool isRecording();

  Future<void> dispose();
}
