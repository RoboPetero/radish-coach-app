import 'dart:convert';

import 'package:radish_coach_app/model/resp/video_parse_resp.dart';

abstract class AnalysisParseOutcome {
  const AnalysisParseOutcome();
}

class AnalysisParseFailure extends AnalysisParseOutcome {
  final String dialogTitle;
  final String dialogContent;
  final String parseResult;
  final String serverMessage;

  const AnalysisParseFailure({
    required this.dialogTitle,
    required this.dialogContent,
    required this.parseResult,
    required this.serverMessage,
  });
}

class AnalysisParseSuccess extends AnalysisParseOutcome {
  final String parseResult;
  final String serverMessage;
  final String? chatSummary;

  const AnalysisParseSuccess({
    required this.parseResult,
    required this.serverMessage,
    required this.chatSummary,
  });
}

class ResolveAnalysisParseOutcomeUseCase {
  AnalysisParseOutcome call(VideoParseResp parseResp) {
    if (parseResp.code == -1) {
      return AnalysisParseFailure(
        dialogTitle: '动作解析失败',
        dialogContent: parseResp.msg ?? '',
        // Keep existing persistence payload for backward compatibility.
        parseResult: '{"error": "解析失败", "message": "',
        serverMessage: '',
      );
    }

    return AnalysisParseSuccess(
      parseResult: jsonEncode(parseResp.toJson()),
      serverMessage: parseResp.summary ?? '分析完成',
      chatSummary: parseResp.summary,
    );
  }
}
