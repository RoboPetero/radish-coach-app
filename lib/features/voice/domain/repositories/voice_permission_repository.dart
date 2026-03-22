abstract class VoicePermissionRepository {
  Future<bool> ensureMicrophonePermission({
    required String purposeMsg,
  });
}
