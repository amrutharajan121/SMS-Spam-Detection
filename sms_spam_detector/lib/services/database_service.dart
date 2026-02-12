import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  static Database? _database;

  factory DatabaseService() {
    return _instance;
  }

  DatabaseService._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = join(databasePath, 'spam_detector.db');

    return await openDatabase(
      path,
      version: 3, // Bump version
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE messages (
            message_id TEXT PRIMARY KEY,
            sender_id TEXT,
            score REAL,
            status TEXT,
            body TEXT,
            timestamp INTEGER,
            is_hidden INTEGER DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE tagged_senders (
            sender_id TEXT PRIMARY KEY
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE messages ADD COLUMN is_hidden INTEGER DEFAULT 0',
          );
        }
        if (oldVersion < 3) {
          await db.execute(
            'CREATE TABLE tagged_senders (sender_id TEXT PRIMARY KEY)',
          );
        }
      },
    );
  }

  Future<void> insertMessage(Map<String, dynamic> message) async {
    final db = await database;
    await db.insert(
      'messages',
      message,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> getMessages() async {
    final db = await database;
    return await db.query('messages', orderBy: 'timestamp DESC');
  }

  Future<List<Map<String, dynamic>>> getMessagesBySection(
    String section,
  ) async {
    final db = await database;
    return await db.query(
      'messages',
      where: 'status = ? AND is_hidden = 0',
      whereArgs: [section],
      orderBy: 'timestamp DESC',
    );
  }

  Future<bool> messageExists(String messageId) async {
    final db = await database;
    final result = await db.query(
      'messages',
      where: 'message_id = ?',
      whereArgs: [messageId],
      limit: 1,
    );
    return result.isNotEmpty;
  }

  Future<void> updateMessageScore(
    String messageId,
    double score,
    String status,
  ) async {
    final db = await database;
    await db.update(
      'messages',
      {'score': score, 'status': status},
      where: 'message_id = ?',
      whereArgs: [messageId],
    );
  }

  Future<void> updateMessageStatus(String messageId, String status) async {
    final db = await database;
    await db.update(
      'messages',
      {'status': status},
      where: 'message_id = ?',
      whereArgs: [messageId],
    );
  }

  Future<void> softDeleteMessage(String messageId) async {
    final db = await database;
    await db.update(
      'messages',
      {'is_hidden': 1},
      where: 'message_id = ?',
      whereArgs: [messageId],
    );
  }

  // Tagging Methods
  Future<void> tagSender(String senderId) async {
    final db = await database;
    await db.transaction((txn) async {
      // 1. Add to tagged_senders
      await txn.insert('tagged_senders', {
        'sender_id': senderId,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);

      // 2. Retroactively move ALL existing messages from this sender to SPAM
      //    We can also set score to 1.0 (certain spam) or leave it.
      //    Let's set score=1.0 for consistency so they look like spam.
      await txn.update(
        'messages',
        {'status': 'spam', 'score': 1.0},
        where: 'sender_id = ?',
        whereArgs: [senderId],
      );
    });
  }

  Future<bool> isSenderTagged(String senderId) async {
    final db = await database;
    final result = await db.query(
      'tagged_senders',
      where: 'sender_id = ?',
      whereArgs: [senderId],
      limit: 1,
    );
    return result.isNotEmpty;
  }

  Future<Set<String>> getAllTaggedSenders() async {
    final db = await database;
    final result = await db.query('tagged_senders');
    return result.map((row) => row['sender_id'] as String).toSet();
  }

  Future<void> untagSender(String senderId) async {
    final db = await database;
    await db.delete(
      'tagged_senders',
      where: 'sender_id = ?',
      whereArgs: [senderId],
    );
  }
}
