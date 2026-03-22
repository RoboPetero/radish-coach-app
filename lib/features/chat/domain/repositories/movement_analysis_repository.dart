import 'package:radish_coach_app/model/req/video_parse_req.dart';
import 'package:radish_coach_app/model/resp/video_parse_resp.dart';

abstract class MovementAnalysisRepository {
  Future<VideoParseResp> analyzeMovement(VideoParseReq request);
}
