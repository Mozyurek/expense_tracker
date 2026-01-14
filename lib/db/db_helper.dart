import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class DBHelper {
  DBHelper._();
  static final DBHelper instance = DBHelper._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'expense_tracker.db');

    return openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE expenses (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            amount REAL NOT NULL,
            date TEXT NOT NULL,
            category TEXT NOT NULL
          );
        ''');

        await db.execute('''
          CREATE TABLE incomes (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            amount REAL NOT NULL,
            date TEXT NOT NULL
          );
        ''');
      },
    );
  }

  // ---------- EXPENSES ----------
  Future<List<Map<String, dynamic>>> getExpenseRows() async {
    final db = await database;
    return db.query('expenses', orderBy: 'date DESC');
  }

  Future<void> insertExpense(Map<String, dynamic> row) async {
    final db = await database;
    await db.insert(
      'expenses',
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteExpense(String id) async {
    final db = await database;
    await db.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- INCOMES ----------
  Future<List<Map<String, dynamic>>> getIncomeRows() async {
    final db = await database;
    return db.query('incomes', orderBy: 'date DESC');
  }

  Future<void> insertIncome(Map<String, dynamic> row) async {
    final db = await database;
    await db.insert(
      'incomes',
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteIncome(String id) async {
    final db = await database;
    await db.delete('incomes', where: 'id = ?', whereArgs: [id]);
  }
}
