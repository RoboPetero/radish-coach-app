import 'package:flutter/foundation.dart';
import 'package:radish_coach_app/util/device_util.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;

  factory DatabaseHelper() {
    _initDatabase();
    return _instance;
  }

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  static Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'chat_database.db');
    return await openDatabase(
      path,
      version: 11, // 升级数据库版本
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  static Future<void> _onUpgrade(
      Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 6) {
      deleteAllChatsFromDatabase();
    }

    // 添加视频路径字段
    if (oldVersion < 7) {
      await db.execute('ALTER TABLE message ADD COLUMN video_path TEXT');
    }
    if (oldVersion <= 11) {
      deleteAllChatsFromDatabase();
    }
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS chat_category(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      action_name TEXT NOT NULL,
      update_time TEXT)''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS message(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      action_name TEXT NOT NULL,
      action_parse TEXT,
      user_message TEXT,
      server_message TEXT,
      ask_time TEXT,
      answer_time TEXT,
      video_path TEXT,
      FOREIGN KEY(action_name) REFERENCES chat_category(action_name))''');
  }

  // 保存到数据库并返回插入记录的ID
  Future<List<int>> saveChatToDatabaseWithId(
      String actionName,
      String parseResult,
      String userMessage,
      String serverMessage,
      String timestamp,
      {String? videoPath}) async {
    final db = await DatabaseHelper().database;
    int cid = await db.insert('chat_category', {
      'action_name': actionName,
      'update_time': MyDeviceUtil.getHistoryPageTime()
    });
    // await db.execute(
    //   """INSERT OR REPLACE INTO chat_category (action_name, update_time)
    //  VALUES (?, ?)""",
    //   [actionName, MyDeviceUtil.getHistoryPageTime()],
    // );

    int id = await db.insert(
      'message',
      {
        'action_name': '$cid',
        'action_parse': parseResult,
        'user_message': userMessage,
        'server_message': serverMessage,
        'ask_time': timestamp,
        'answer_time': MyDeviceUtil.getCurrentTime(),
        'video_path': videoPath,
      },
    );
    debugPrint('保存成功，记录ID: $id');
    return [cid, id];
  }

  // 保存到数据库
  Future<void> saveChatToDatabase(
      String? action,
      String actionName,
      String parseResult,
      String userMessage,
      String serverMessage,
      String timestamp,
      {String? videoPath}) async {
    final db = await DatabaseHelper().database;
    // await db.execute(
    //   """INSERT INTO chat_category (action_name, update_time)
    //  VALUES (?, ?)""",
    //   [actionName, MyDeviceUtil.getHistoryPageTime()],
    // );
    // await db.execute(
    //   """INSERT OR REPLACE INTO chat_category (action_name, update_time)
    //  VALUES (?, ?)""",
    //   [actionName, MyDeviceUtil.getHistoryPageTime()],
    // );
    if (action == null) {
      int cid = await db.insert('chat_category', {
        'action_name': actionName,
        'update_time': MyDeviceUtil.getHistoryPageTime()
      });
      action = '$cid';
    }
    await db.insert(
      'message',
      {
        'action_name': '$action',
        'action_parse': parseResult,
        'user_message': userMessage,
        'server_message': serverMessage,
        'ask_time': timestamp,
        'answer_time': MyDeviceUtil.getCurrentTime(),
        'video_path': videoPath,
      },
    );
    debugPrint('保存成功');
  }

  // 更新数据库中的聊天记录
  Future<void> updateChatInDatabase(int messageId, String parseResult,
      String serverMessage, String answerTime,
      {String? videoPath}) async {
    final db = await DatabaseHelper().database;

    Map<String, dynamic> updateData = {
      'action_parse': parseResult,
      'server_message': serverMessage,
      'answer_time': answerTime,
    };

    // 如果提供了视频路径，则也更新视频路径
    if (videoPath != null) {
      updateData['video_path'] = videoPath;
    }

    await db.update(
      'message',
      updateData,
      where: 'id = ?',
      whereArgs: [messageId],
    );
    debugPrint('更新成功');
  }

  Future<List<Map<String, dynamic>>> getCategories() async {
    final db = await DatabaseHelper().database;
    // 获取分类列表（按最后消息时间倒序）
    final categories =
        await db.query('chat_category', orderBy: 'update_time ASC');
    print("categories: $categories");
    return categories;
  }

  Future<List<Map<String, dynamic>>> getMessagesByCategory(
      String category) async {
    final db = await DatabaseHelper().database;
    final messages = await db.query(
      'message',
      where: 'action_name = ?',
      whereArgs: [category],
      orderBy: 'answer_time ASC',
    );
    print("messages: $messages");
    return messages;
  }

  static Future<void> deleteAllChatsFromDatabase() async {
    final db = await DatabaseHelper().database;
    await db.delete('chat_history');
    await db.delete('chat_category');
    await db.delete('message');
    debugPrint('所有聊天记录已删除');
  }
}
