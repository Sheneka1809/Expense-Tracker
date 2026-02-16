import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DBHelper {
  // Singleton instance
  static final DBHelper _instance = DBHelper._internal();
  factory DBHelper() => _instance;
  DBHelper._internal();

  static Database? _db;

  // Database name
  static const String _dbName = "expense_tracker.db";
  static const int _dbVersion = 1;

  // Open DB
  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDB();
    return _db!;
  }

  // Initialize DB
  Future<Database> _initDB() async {
    String dbPath = await getDatabasesPath();
    String path = join(dbPath, _dbName);

    return await openDatabase(path, version: _dbVersion, onCreate: _onCreate);
  }

  // Create tables
  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        icon TEXT,
        color TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        category_id INTEGER,
        amount REAL NOT NULL,
        date TEXT NOT NULL,
        type TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES categories (id)
      )
    ''');

    // Insert default categories
    await db.insert('categories', {"name": "Food", "icon": "🍔"});
    await db.insert('categories', {"name": "Groceries", "icon": "🛒"});
    await db.insert('categories', {"name": "Shopping", "icon": "🛍️"});
    await db.insert('categories', {"name": "Travel", "icon": "🚕"});
    await db.insert('categories', {"name": "Bills", "icon": "💡"});
    await db.insert('categories', {"name": "General", "icon": "💳"});
  }

  // Close DB
  Future close() async {
    final db = await database;
    db.close();
  }
}
