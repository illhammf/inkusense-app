import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/activity_model.dart';
import '../models/ingatku_score_model.dart';

class LocalDbService {
  static final LocalDbService _instance = LocalDbService._internal();
  factory LocalDbService() => _instance;
  LocalDbService._internal();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'inkusense_local.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE activities(
        local_id INTEGER PRIMARY KEY AUTOINCREMENT,
        id TEXT,
        user_id TEXT NOT NULL,
        judul TEXT NOT NULL,
        waktu_mulai TEXT NOT NULL,
        waktu_selesai TEXT NOT NULL,
        deskripsi TEXT,
        is_completed INTEGER NOT NULL,
        created_at TEXT,
        is_synced INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE ingatku_scores(
        local_id INTEGER PRIMARY KEY AUTOINCREMENT,
        id TEXT,
        user_id TEXT NOT NULL,
        score INTEGER NOT NULL,
        total_questions INTEGER NOT NULL,
        created_at TEXT,
        is_synced INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  // --- Activities CRUD ---
  Future<int> insertActivity(ActivityModel activity) async {
    final db = await database;
    return await db.insert('activities', activity.toLocalJson(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<ActivityModel>> getActivities(String userId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'activities',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'waktu_mulai ASC',
    );
    return List.generate(maps.length, (i) => ActivityModel.fromJson(maps[i]));
  }
  
  Future<void> updateActivity(ActivityModel activity) async {
    final db = await database;
    await db.update(
      'activities',
      activity.toLocalJson(),
      where: 'local_id = ?',
      whereArgs: [activity.localId],
    );
  }

  Future<List<ActivityModel>> getUnsyncedActivities() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('activities', where: 'is_synced = 0');
    return List.generate(maps.length, (i) => ActivityModel.fromJson(maps[i]));
  }

  // --- IngatKu Scores CRUD ---
  Future<int> insertScore(IngatkuScoreModel score) async {
    final db = await database;
    return await db.insert('ingatku_scores', score.toLocalJson(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<IngatkuScoreModel>> getScores(String userId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'ingatku_scores',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return List.generate(maps.length, (i) => IngatkuScoreModel.fromJson(maps[i]));
  }

  Future<List<IngatkuScoreModel>> getUnsyncedScores() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('ingatku_scores', where: 'is_synced = 0');
    return List.generate(maps.length, (i) => IngatkuScoreModel.fromJson(maps[i]));
  }
}
