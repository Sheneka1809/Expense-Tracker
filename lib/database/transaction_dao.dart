import 'package:expense_tracker/database/db_helper.dart';
import 'package:expense_tracker/database/models/transaction_model.dart';
import 'package:sqflite/sqflite.dart';
import 'package:intl/intl.dart';

class TransactionDAO {
  final DBHelper _dbHelper = DBHelper();

  // NEW: Get total monthly expenses (type = expense)
  Future<double> getTotalMonthlyExpenses(String yearMonth) async {
    Database db = await _dbHelper.database;
    final result = await db.rawQuery(
      '''
      SELECT SUM(amount) as total FROM transactions
      WHERE type = 'expense' AND date LIKE ?
    ''',
      ['$yearMonth%'],
    );

    return result.first['total'] != null
        ? (result.first['total'] as num).toDouble()
        : 0.0;
  }

  Future<void> updateTransactionCategory(
    int transactionId,
    int categoryId,
  ) async {
    final db = await DBHelper().database; // ✅ fixed
    await db.update(
      'transactions',
      {'category_id': categoryId},
      where: 'id = ?',
      whereArgs: [transactionId],
    );
  }

  // Add Transaction
  Future<int> insertTransaction(TransactionModel transaction) async {
    Database db = await _dbHelper.database;
    return await db.insert(
      'transactions',
      transaction.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Get All Transactions
  Future<List<TransactionModel>> getAllTransactions() async {
    Database db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query('transactions');

    return List.generate(maps.length, (i) {
      return TransactionModel.fromMap(maps[i]);
    });
  }

  // Update Transaction
  Future<int> updateTransaction(TransactionModel transaction) async {
    Database db = await _dbHelper.database;
    return await db.update(
      'transactions',
      transaction.toMap(),
      where: 'id = ?',
      whereArgs: [transaction.id],
    );
  }

  // Delete Transaction
  Future<int> deleteTransaction(int id) async {
    Database db = await _dbHelper.database;
    return await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  // Get Transactions by Category ID
  Future<List<TransactionModel>> getTransactionsByCategory(
    int categoryId,
  ) async {
    Database db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'transactions',
      where: 'category_id = ?',
      whereArgs: [categoryId],
    );

    return List.generate(maps.length, (i) {
      return TransactionModel.fromMap(maps[i]);
    });
  }

  // New: Get transactions for a given month (YYYY-MM)
  Future<List<TransactionModel>> getTransactionsByMonth(
    String yearMonth,
  ) async {
    Database db = await _dbHelper.database;
    // Using LIKE to match '2024-08%'
    final List<Map<String, dynamic>> maps = await db.query(
      'transactions',
      where: 'date LIKE ?',
      whereArgs: ['$yearMonth%'],
    );

    return List.generate(maps.length, (i) {
      return TransactionModel.fromMap(maps[i]);
    });
  }

  // New: Get transactions for a date range (e.g., for weekly data)
  Future<List<TransactionModel>> getTransactionsByDateRange(
    String startDate,
    String endDate,
  ) async {
    Database db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'transactions',
      where: 'date >= ? AND date <= ?',
      whereArgs: [startDate, endDate],
    );

    return List.generate(maps.length, (i) {
      return TransactionModel.fromMap(maps[i]);
    });
  }

  // Get monthly spending totals for the last N months
  Future<Map<String, double>> getMonthlySpending(int monthsBack) async {
    Database db = await _dbHelper.database;
    final now = DateTime.now();
    Map<String, double> monthlyData = {};

    for (int i = monthsBack - 1; i >= 0; i--) {
      final monthStart = DateTime(now.year, now.month - i, 1);
      final monthEnd = DateTime(now.year, now.month - i + 1, 1).subtract(Duration(days: 1));
      final yearMonth = DateFormat('yyyy-MM').format(monthStart);

      final result = await db.rawQuery(
        '''
        SELECT SUM(amount) as total FROM transactions
        WHERE type = 'expense' AND date >= ? AND date <= ?
        ''',
        [monthStart.toIso8601String(), monthEnd.toIso8601String()],
      );

      monthlyData[yearMonth] = result.first['total'] != null
          ? (result.first['total'] as num).toDouble()
          : 0.0;
    }

    return monthlyData;
  }

  // Get weekly spending for current month
  Future<List<double>> getWeeklySpendingCurrentMonth() async {
    Database db = await _dbHelper.database;
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final monthEnd = DateTime(now.year, now.month + 1, 1).subtract(Duration(days: 1));

    List<double> weeklyTotals = [0.0, 0.0, 0.0, 0.0, 0.0]; // 5 weeks max

    final transactions = await getTransactionsByDateRange(
      monthStart.toIso8601String(),
      monthEnd.toIso8601String(),
    );

    for (var txn in transactions) {
      if (txn.type.toLowerCase() == 'expense') {
        // Calculate which week of the month
        int dayOfMonth = txn.date.day;
        int weekIndex = ((dayOfMonth - 1) ~/ 7); // 0-based week index
        if (weekIndex < 5) {
          weeklyTotals[weekIndex] += txn.amount;
        }
      }
    }

    return weeklyTotals;
  }
}
