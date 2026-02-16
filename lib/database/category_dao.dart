import 'package:expense_tracker/database/db_helper.dart';
import 'package:expense_tracker/database/models/category_model.dart';
import 'package:sqflite/sqflite.dart';

class CategoryDAO {
  final DBHelper _dbHelper = DBHelper();

  // Add Category
  Future<int> insertCategory(CategoryModel category) async {
    Database db = await _dbHelper.database;
    return await db.insert(
      'categories',
      category.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Get Category by Name
  Future<CategoryModel?> getCategoryByName(String name) async {
    Database db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'categories',
      where: 'LOWER(name) = ?',
      whereArgs: [name.toLowerCase()],
      limit: 1,
    );

    if (maps.isNotEmpty) {
      return CategoryModel.fromMap(maps.first);
    }
    return null;
  }

  // Get All Categories
  Future<List<CategoryModel>> getAllCategories() async {
    Database db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query('categories');

    return List.generate(maps.length, (i) {
      return CategoryModel.fromMap(maps[i]);
    });
  }

  // Update Category
  Future<int> updateCategory(CategoryModel category) async {
    Database db = await _dbHelper.database;
    return await db.update(
      'categories',
      category.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  // Delete Category
  Future<int> deleteCategory(int id) async {
    Database db = await _dbHelper.database;
    return await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }
}
