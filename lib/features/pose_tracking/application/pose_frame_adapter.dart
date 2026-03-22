import 'package:flutter_posetracker/flutter_posetracker.dart';

class CompatiblePoseFrame {
  final List<List<double>> points;
  final List<double> scores;
  final List<double>? bbox;
  final List<List<double>> worldLandmarks;
  final PoseTrackingBackend backend;
  final PosePayloadFormat format;
  final PosePersonFrame rawPerson;

  const CompatiblePoseFrame({
    required this.points,
    required this.scores,
    required this.bbox,
    required this.worldLandmarks,
    required this.backend,
    required this.format,
    required this.rawPerson,
  });
}

class CompatiblePoseBatch {
  final List<CompatiblePoseFrame> persons;
  final int? frameTimeMs;
  final bool isEndOfStream;
  final PoseTrackingBackend backend;
  final PosePayloadFormat format;

  const CompatiblePoseBatch({
    required this.persons,
    required this.frameTimeMs,
    required this.isEndOfStream,
    required this.backend,
    required this.format,
  });

  static CompatiblePoseBatch? tryParse(dynamic raw) {
    final parsed = PoseFrameBatch.tryParse(raw);
    if (parsed == null) {
      return null;
    }
    final persons = parsed.persons
        .map(
          (person) => CompatiblePoseFrame(
            points: person.toLegacyPoints26(),
            scores: person.toLegacyScores26(),
            bbox: person.bbox?.toList(),
            worldLandmarks: person.worldLandmarks
                .map((point) => <double>[point.x, point.y, point.z])
                .toList(growable: false),
            backend: parsed.backend,
            format: person.format,
            rawPerson: person,
          ),
        )
        .toList(growable: false);
    return CompatiblePoseBatch(
      persons: persons,
      frameTimeMs: parsed.frameTimeMs,
      isEndOfStream: parsed.isEndOfStream,
      backend: parsed.backend,
      format: parsed.format,
    );
  }

  List<List<List<double>>> toLegacyKeypointsBatch() {
    return persons.map((person) => person.points).toList(growable: false);
  }

  List<List<double>> toLegacyScoresBatch() {
    return persons.map((person) => person.scores).toList(growable: false);
  }

  List<List<double>> toLegacyBboxesBatch() {
    return persons
        .where((person) => person.bbox != null)
        .map((person) => person.bbox!)
        .toList(growable: false);
  }
}
