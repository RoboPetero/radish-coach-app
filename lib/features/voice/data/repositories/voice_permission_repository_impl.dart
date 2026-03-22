import 'package:radish_coach_app/features/voice/domain/repositories/voice_permission_repository.dart';
import 'package:radish_coach_app/util/device_permission_util.dart';

class VoicePermissionRepositoryImpl implements VoicePermissionRepository {
  @override
  Future<bool> ensureMicrophonePermission({
    required String purposeMsg,
  }) {
    return DevicePermissionUtil.microphonePermissionReq(
      purposeMsg: purposeMsg,
    );
  }
}
