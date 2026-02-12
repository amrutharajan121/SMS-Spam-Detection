import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('spam_detector.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(path, version: 1, onCreate: _createDB);
  }

  Future _createDB(Database db, int version) async {
    // fast_path table: sender_id -> status (0: unknown, 1: ham, 2: spam)
    await db.execute('''
      CREATE TABLE fast_path (
        sender_id TEXT PRIMARY KEY,
        status INTEGER NOT NULL
      )
    ''');
    
    // url_cache table: url_hash -> is_safe (0: unsafe, 1: safe)
    await db.execute('''
      CREATE TABLE url_cache (
        url_hash TEXT PRIMARY KEY,
        is_safe INTEGER NOT NULL,
        timestamp INTEGER NOT NULL
      )
    ''');
  }

  Future<int?> getSenderStatus(String senderId) async {
    final db = await instance.database;
    final result = await db.query(
      'fast_path',
      columns: ['status'],
      where: 'sender_id = ?',
      whereArgs: [senderId],
    );

    if (result.isNotEmpty) {
      return result.first['status'] as int;
    } else {
      return null;
    }
  }

  Future<void> setSenderStatus(String senderId, int status) async {
    final db = await instance.database;
    await db.insert(
      'fast_path',
      {'sender_id': senderId, 'status': status},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // --- URL Cache ---
  Future<bool?> getUrlSafety(String urlHash) async {
    final db = await instance.database;
    final result = await db.query(
      'url_cache',
      columns: ['is_safe'],
      where: 'url_hash = ?',
      whereArgs: [urlHash],
    );
    if (result.isNotEmpty) {
      return (result.first['is_safe'] as int) == 1;
    }
    return null;
  }

  Future<void> cacheUrlSafety(String urlHash, bool isSafe) async {
    final db = await instance.database;
    await db.insert(
      'url_cache',
      {
        'url_hash': urlHash,
        'is_safe': isSafe ? 1 : 0,
        'timestamp': DateTime.now().millisecondsSinceEpoch
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
