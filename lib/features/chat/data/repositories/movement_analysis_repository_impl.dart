import 'package:radish_coach_app/api/radish_api.dart';
import 'package:radish_coach_app/features/chat/domain/repositories/movement_analysis_repository.dart';
import 'package:radish_coach_app/model/req/video_parse_req.dart';
import 'package:radish_coach_app/model/resp/video_parse_resp.dart';

class MovementAnalysisRepositoryImpl implements MovementAnalysisRepository {
  @override
  Future<VideoParseResp> analyzeMovement(VideoParseReq request) {
    return RadishApi.getMovementImage(request);
  }
}
