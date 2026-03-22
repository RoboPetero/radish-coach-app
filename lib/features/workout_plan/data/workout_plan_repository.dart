import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

import 'package:radish_coach_app/features/workout_plan/domain/models/workout_plan.dart';

class WorkoutPlanRepository {
  static final WorkoutPlanRepository _instance =
      WorkoutPlanRepository._internal();
  static Database? _database;
  static const List<String> _orderedWeekdays = <String>[
    '周一',
    '周二',
    '周三',
    '周四',
    '周五',
    '周六',
    '周日',
  ];
  static const String _restCategory = '休息';
  static const String _weekdayOrderBy =
      "CASE day "
      "WHEN '周一' THEN 1 "
      "WHEN '周二' THEN 2 "
      "WHEN '周三' THEN 3 "
      "WHEN '周四' THEN 4 "
      "WHEN '周五' THEN 5 "
      "WHEN '周六' THEN 6 "
      "WHEN '周日' THEN 7 "
      "ELSE 99 END, id ASC";

  factory WorkoutPlanRepository() => _instance;

  WorkoutPlanRepository._internal();

  Future<Database> get _db async {
    if (_database != null) return _database!;
    _database = await _initDb();
    return _database!;
  }

  static Future<Database> _initDb() async {
    final String path =
        join(await getDatabasesPath(), 'workout_plan.db');
    return openDatabase(
      path,
      version: 3,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  static Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createDailyLogTable(db);
    }
    if (oldVersion < 3) {
      await _addExerciseSortOrderColumn(db);
      await _backfillExerciseSortOrder(db);
    }
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS workout_plan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS workout_session (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        plan_id INTEGER NOT NULL,
        day TEXT NOT NULL,
        category TEXT NOT NULL,
        FOREIGN KEY (plan_id) REFERENCES workout_plan(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS workout_exercise (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        sets INTEGER NOT NULL,
        reps INTEGER NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        is_completed INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (session_id) REFERENCES workout_session(id) ON DELETE CASCADE
      )
    ''');
    await _createDailyLogTable(db);
  }

  static Future<void> _createDailyLogTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS workout_daily_log (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        category TEXT NOT NULL,
        total_exercises INTEGER NOT NULL DEFAULT 0,
        completed_exercises INTEGER NOT NULL DEFAULT 0,
        calories REAL NOT NULL DEFAULT 0,
        UNIQUE(date)
      )
    ''');
  }

  static Future<void> _addExerciseSortOrderColumn(Database db) async {
    final List<Map<String, dynamic>> columns =
        await db.rawQuery('PRAGMA table_info(workout_exercise)');
    final bool hasSortOrder = columns.any(
      (column) => (column['name'] ?? '').toString() == 'sort_order',
    );
    if (hasSortOrder) return;
    await db.execute(
      'ALTER TABLE workout_exercise '
      'ADD COLUMN sort_order INTEGER NOT NULL DEFAULT 0',
    );
  }

  static Future<void> _backfillExerciseSortOrder(Database db) async {
    final List<Map<String, dynamic>> sessions =
        await db.query('workout_session', columns: ['id']);
    for (final Map<String, dynamic> row in sessions) {
      final int sessionId = row['id'] as int;
      final List<Map<String, dynamic>> exercises = await db.query(
        'workout_exercise',
        columns: ['id'],
        where: 'session_id = ?',
        whereArgs: [sessionId],
        orderBy: 'id ASC',
      );
      final Batch batch = db.batch();
      for (int i = 0; i < exercises.length; i++) {
        batch.update(
          'workout_exercise',
          {'sort_order': i},
          where: 'id = ?',
          whereArgs: [exercises[i]['id'] as int],
        );
      }
      if (exercises.isNotEmpty) {
        await batch.commit(noResult: true);
      }
    }
  }

  /// Save a full [WorkoutPlan] (sessions + exercises) in one transaction.
  /// Replaces any existing plan so only the latest plan is active.
  Future<int> savePlan(WorkoutPlan plan) async {
    final db = await _db;
    return db.transaction((txn) async {
      await txn.delete('workout_exercise');
      await txn.delete('workout_session');
      await txn.delete('workout_plan');

      final int planId = await txn.insert('workout_plan', {
        'title': plan.title,
        'created_at': plan.createdAt,
      });

      final List<WorkoutSession> sessionsToSave =
          _withMissingRestSessions(plan.sessions);
      for (final session in sessionsToSave) {
        final int sessionId = await txn.insert('workout_session', {
          'plan_id': planId,
          'day': session.day,
          'category': session.category,
        });
        for (int index = 0; index < session.exercises.length; index++) {
          final exercise = session.exercises[index];
          await txn.insert('workout_exercise', {
            'session_id': sessionId,
            'name': exercise.name,
            'sets': exercise.sets,
            'reps': exercise.reps,
            'sort_order': index,
            'is_completed': 0,
          });
        }
      }
      return planId;
    });
  }

  /// Load the current plan with all sessions and exercises.
  Future<WorkoutPlan?> loadPlan() async {
    final db = await _db;
    final List<Map<String, dynamic>> planRows =
        await db.query('workout_plan', limit: 1, orderBy: 'id DESC');
    if (planRows.isEmpty) return null;

    final Map<String, dynamic> planRow = planRows.first;
    final int planId = planRow['id'] as int;

    List<Map<String, dynamic>> sessionRows = await _loadSessionRows(db, planId);
    final bool insertedMissingDays = await _insertMissingRestSessions(
      db: db,
      planId: planId,
      sessionRows: sessionRows,
    );
    if (insertedMissingDays) {
      sessionRows = await _loadSessionRows(db, planId);
    }

    final List<WorkoutSession> sessions = <WorkoutSession>[];
    for (final sRow in sessionRows) {
      final int sessionId = sRow['id'] as int;
      final List<Map<String, dynamic>> exerciseRows = await db.query(
        'workout_exercise',
        where: 'session_id = ?',
        whereArgs: [sessionId],
        orderBy: 'sort_order ASC, id ASC',
      );
      final List<WorkoutExercise> exercises = exerciseRows
          .map((e) => WorkoutExercise(
                id: e['id'] as int,
                sessionId: sessionId,
                name: e['name'] as String,
                sets: e['sets'] as int,
                reps: e['reps'] as int,
                isCompleted: (e['is_completed'] as int) == 1,
              ))
          .toList();
      sessions.add(WorkoutSession(
        id: sessionId,
        planId: planId,
        day: sRow['day'] as String,
        category: sRow['category'] as String,
        exercises: exercises,
      ));
    }

    return WorkoutPlan(
      id: planId,
      title: planRow['title'] as String,
      createdAt: planRow['created_at'] as String,
      sessions: sessions,
    );
  }

  List<WorkoutSession> _withMissingRestSessions(List<WorkoutSession> source) {
    final List<WorkoutSession> sessions = List<WorkoutSession>.from(source);
    final Set<String> existingDays = <String>{};
    for (final session in source) {
      existingDays.add(session.day.trim());
    }
    for (final day in _orderedWeekdays) {
      if (existingDays.contains(day)) {
        continue;
      }
      sessions.add(
        WorkoutSession(
          day: day,
          category: _restCategory,
          exercises: <WorkoutExercise>[],
        ),
      );
    }
    return sessions;
  }

  Future<List<Map<String, dynamic>>> _loadSessionRows(
    Database db,
    int planId,
  ) {
    return db.query(
      'workout_session',
      where: 'plan_id = ?',
      whereArgs: [planId],
      orderBy: _weekdayOrderBy,
    );
  }

  Future<bool> _insertMissingRestSessions({
    required Database db,
    required int planId,
    required List<Map<String, dynamic>> sessionRows,
  }) async {
    final Set<String> existingDays = <String>{};
    for (final row in sessionRows) {
      existingDays.add((row['day'] ?? '').toString().trim());
    }
    final List<String> missingDays = _orderedWeekdays
        .where((day) => !existingDays.contains(day))
        .toList(growable: false);
    if (missingDays.isEmpty) {
      return false;
    }
    await db.transaction((txn) async {
      for (final day in missingDays) {
        await txn.insert('workout_session', {
          'plan_id': planId,
          'day': day,
          'category': _restCategory,
        });
      }
    });
    return true;
  }

  /// Toggle the completion state of a single exercise.
  Future<void> toggleExercise(int exerciseId, bool completed) async {
    final db = await _db;
    await db.update(
      'workout_exercise',
      {'is_completed': completed ? 1 : 0},
      where: 'id = ?',
      whereArgs: [exerciseId],
    );
  }

  /// Delete a single exercise by id.
  Future<void> deleteExercise(int exerciseId) async {
    final db = await _db;
    await db.delete(
      'workout_exercise',
      where: 'id = ?',
      whereArgs: [exerciseId],
    );
  }

  Future<void> updateExerciseSetsReps(int exerciseId, int sets, int reps) async {
    final db = await _db;
    await db.update(
      'workout_exercise',
      {'sets': sets, 'reps': reps},
      where: 'id = ?',
      whereArgs: [exerciseId],
    );
  }

  /// Replace exercise name by id.
  Future<void> updateExerciseName(int exerciseId, String name) async {
    final db = await _db;
    await db.update(
      'workout_exercise',
      {'name': name},
      where: 'id = ?',
      whereArgs: [exerciseId],
    );
  }

  /// Add multiple exercises to one session.
  Future<void> addExercisesToSession({
    required int sessionId,
    required List<String> names,
    int sets = 4,
    int reps = 12,
    String? updateCategory,
  }) async {
    if (names.isEmpty) return;
    final db = await _db;
    await db.transaction((txn) async {
      final String normalizedCategory = (updateCategory ?? '').trim();
      if (normalizedCategory.isNotEmpty) {
        await txn.update(
          'workout_session',
          {'category': normalizedCategory},
          where: 'id = ?',
          whereArgs: [sessionId],
        );
      }
      final List<Map<String, Object?>> maxOrderRows = await txn.rawQuery(
        'SELECT MAX(sort_order) AS max_order '
        'FROM workout_exercise '
        'WHERE session_id = ?',
        [sessionId],
      );
      int nextSortOrder =
          ((maxOrderRows.first['max_order'] as num?)?.toInt() ?? -1) + 1;
      final batch = txn.batch();
      int insertCount = 0;
      for (final rawName in names) {
        final String name = rawName.trim();
        if (name.isEmpty) continue;
        insertCount++;
        batch.insert('workout_exercise', {
          'session_id': sessionId,
          'name': name,
          'sets': sets,
          'reps': reps,
          'sort_order': nextSortOrder++,
          'is_completed': 0,
        });
      }
      if (insertCount > 0) {
        await batch.commit(noResult: true);
      }
    });
  }

  Future<void> reorderExercises({
    required int sessionId,
    required List<int> orderedExerciseIds,
  }) async {
    if (orderedExerciseIds.isEmpty) return;
    final db = await _db;
    await db.transaction((txn) async {
      final List<Map<String, dynamic>> existingRows = await txn.query(
        'workout_exercise',
        columns: ['id'],
        where: 'session_id = ?',
        whereArgs: [sessionId],
      );
      if (existingRows.isEmpty) return;
      final Set<int> existingIds =
          existingRows.map((row) => row['id'] as int).toSet();
      final List<int> filteredIds = orderedExerciseIds
          .where((id) => existingIds.contains(id))
          .toList(growable: true);
      for (final id in existingIds) {
        if (!filteredIds.contains(id)) {
          filteredIds.add(id);
        }
      }
      final Batch batch = txn.batch();
      for (int index = 0; index < filteredIds.length; index++) {
        batch.update(
          'workout_exercise',
          {'sort_order': index},
          where: 'id = ? AND session_id = ?',
          whereArgs: [filteredIds[index], sessionId],
        );
      }
      await batch.commit(noResult: true);
    });
  }

  /// Delete the current plan.
  Future<void> deletePlan() async {
    final db = await _db;
    await db.delete('workout_exercise');
    await db.delete('workout_session');
    await db.delete('workout_plan');
  }

  /// Upsert a daily log entry (insert or update by date).
  Future<void> upsertDailyLog({
    required String date,
    required String category,
    required int totalExercises,
    required int completedExercises,
  }) async {
    final db = await _db;
    final existing = await db.query(
      'workout_daily_log',
      columns: ['date'],
      where: 'date = ?',
      whereArgs: [date],
      limit: 1,
    );
    if (existing.isEmpty) {
      await db.insert(
        'workout_daily_log',
        {
          'date': date,
          'category': category,
          'total_exercises': totalExercises,
          'completed_exercises': completedExercises,
          'calories': 0.0,
        },
      );
      return;
    }
    await db.update(
      'workout_daily_log',
      {
        'category': category,
        'total_exercises': totalExercises,
        'completed_exercises': completedExercises,
      },
      where: 'date = ?',
      whereArgs: [date],
    );
  }

  /// Add calories to a daily log entry for the given date.
  Future<void> addCalories(String date, double calories) async {
    final db = await _db;
    final existing = await db.query(
      'workout_daily_log',
      where: 'date = ?',
      whereArgs: [date],
    );
    if (existing.isNotEmpty) {
      final double current = (existing.first['calories'] as num?)?.toDouble() ?? 0;
      await db.update(
        'workout_daily_log',
        {'calories': current + calories},
        where: 'date = ?',
        whereArgs: [date],
      );
    } else {
      await db.insert('workout_daily_log', {
        'date': date,
        'category': '',
        'total_exercises': 0,
        'completed_exercises': 0,
        'calories': calories,
      });
    }
  }

  /// Load daily logs for a given month (yyyy-MM prefix).
  Future<List<WorkoutDailyLog>> loadMonthlyLogs(int year, int month) async {
    final db = await _db;
    final String prefix =
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';
    final rows = await db.query(
      'workout_daily_log',
      where: "date LIKE ?",
      whereArgs: ['$prefix%'],
      orderBy: 'date ASC',
    );
    return rows
        .map((r) => WorkoutDailyLog(
              id: r['id'] as int,
              date: r['date'] as String,
              category: (r['category'] as String?) ?? '',
              totalExercises: (r['total_exercises'] as int?) ?? 0,
              completedExercises: (r['completed_exercises'] as int?) ?? 0,
              calories: (r['calories'] as num?)?.toDouble() ?? 0,
            ))
        .toList();
  }

  /// Load daily logs in inclusive [startDate, endDate].
  /// Date format must be yyyy-MM-dd.
  Future<List<WorkoutDailyLog>> loadLogsByDateRange({
    required String startDate,
    required String endDate,
  }) async {
    final db = await _db;
    final rows = await db.query(
      'workout_daily_log',
      where: 'date >= ? AND date <= ?',
      whereArgs: [startDate, endDate],
      orderBy: 'date ASC',
    );
    return rows
        .map((r) => WorkoutDailyLog(
              id: r['id'] as int,
              date: r['date'] as String,
              category: (r['category'] as String?) ?? '',
              totalExercises: (r['total_exercises'] as int?) ?? 0,
              completedExercises: (r['completed_exercises'] as int?) ?? 0,
              calories: (r['calories'] as num?)?.toDouble() ?? 0,
            ))
        .toList();
  }
}
