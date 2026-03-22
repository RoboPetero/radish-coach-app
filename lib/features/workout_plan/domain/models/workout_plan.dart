class WorkoutPlan {
  WorkoutPlan({
    this.id,
    required this.title,
    required this.createdAt,
    required this.sessions,
  });

  factory WorkoutPlan.fromJson(Map<String, dynamic> json) {
    final List<WorkoutSession> sessions = <WorkoutSession>[];
    final dynamic rawSessions = json['sessions'];
    if (rawSessions is List) {
      for (final dynamic item in rawSessions) {
        if (item is Map<String, dynamic>) {
          sessions.add(WorkoutSession.fromJson(item));
        }
      }
    }
    return WorkoutPlan(
      title: (json['title'] ?? '').toString(),
      createdAt: DateTime.now().toIso8601String(),
      sessions: sessions,
    );
  }

  int? id;
  String title;
  String createdAt;
  List<WorkoutSession> sessions;

  bool get isAllCompleted =>
      sessions.isNotEmpty &&
      sessions.every((s) => s.exercises.every((e) => e.isCompleted));

  int get totalExercises =>
      sessions.fold(0, (sum, s) => sum + s.exercises.length);

  int get completedExercises => sessions.fold(
      0, (sum, s) => sum + s.exercises.where((e) => e.isCompleted).length);
}

class WorkoutSession {
  WorkoutSession({
    this.id,
    this.planId,
    required this.day,
    required this.category,
    required this.exercises,
  });

  factory WorkoutSession.fromJson(Map<String, dynamic> json) {
    final List<WorkoutExercise> exercises = <WorkoutExercise>[];
    final dynamic rawExercises = json['exercises'];
    if (rawExercises is List) {
      for (final dynamic item in rawExercises) {
        if (item is Map<String, dynamic>) {
          exercises.add(WorkoutExercise.fromJson(item));
        }
      }
    }
    return WorkoutSession(
      day: (json['day'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      exercises: exercises,
    );
  }

  int? id;
  int? planId;
  String day;
  String category;
  List<WorkoutExercise> exercises;

  bool get isAllCompleted =>
      exercises.isNotEmpty && exercises.every((e) => e.isCompleted);

  int get completedCount => exercises.where((e) => e.isCompleted).length;
}

class WorkoutExercise {
  WorkoutExercise({
    this.id,
    this.sessionId,
    required this.name,
    required this.sets,
    required this.reps,
    this.isCompleted = false,
  });

  factory WorkoutExercise.fromJson(Map<String, dynamic> json) {
    return WorkoutExercise(
      name: (json['name'] ?? '').toString(),
      sets: (json['sets'] as num?)?.toInt() ?? 0,
      reps: (json['reps'] as num?)?.toInt() ?? 0,
    );
  }

  int? id;
  int? sessionId;
  String name;
  int sets;
  int reps;
  bool isCompleted;
}

class WorkoutDailyLog {
  WorkoutDailyLog({
    this.id,
    required this.date,
    required this.category,
    required this.totalExercises,
    required this.completedExercises,
    this.calories = 0,
  });

  int? id;
  String date;
  String category;
  int totalExercises;
  int completedExercises;
  double calories;

  bool get isCompleted =>
      totalExercises > 0 && completedExercises >= totalExercises;

  String get progressText =>
      isCompleted ? '完成' : '$completedExercises/$totalExercises';
}
