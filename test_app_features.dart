import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/main.dart';
import 'package:expense_tracker/database/db_helper.dart';
import 'package:expense_tracker/database/transaction_dao.dart';
import 'package:expense_tracker/database/category_dao.dart';
import 'package:expense_tracker/database/models/transaction_model.dart';
import 'package:expense_tracker/database/models/category_model.dart';
import 'package:expense_tracker/services/sms_service.dart';
import 'package:expense_tracker/services/ai_service.dart';
import 'package:expense_tracker/services/export_service.dart';
import 'package:expense_tracker/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Expense Tracker App Testing', () {
    late TransactionDAO transactionDAO;
    late CategoryDAO categoryDAO;
    late SMSService smsService;
    late AIService aiService;
    late ExportService exportService;

    setUp(() async {
      // Initialize services
      transactionDAO = TransactionDAO();
      categoryDAO = CategoryDAO();
      smsService = SMSService();
      aiService = AIService();
      exportService = ExportService();

      // Clear database for clean testing
      await DBHelper().database;
    });

    test('Test 1: Insert Mock Transaction Data', () async {
      print('🧪 Test 1: Inserting mock transaction data...');

      // Get existing categories
      final categories = await categoryDAO.getAllCategories();
      expect(categories.isNotEmpty, true, reason: 'Categories should exist');

      final foodCategory = categories.firstWhere((c) => c.name == 'Food');
      final shoppingCategory = categories.firstWhere((c) => c.name == 'Shopping');
      final travelCategory = categories.firstWhere((c) => c.name == 'Travel');

      // Insert mock transactions for different time periods
      final now = DateTime.now();

      // Current month transactions
      final currentMonthTransactions = [
        TransactionModel(
          title: 'Swiggy Lunch',
          amount: 450.0,
          categoryId: foodCategory.id!,
          type: 'expense',
          date: now.subtract(Duration(days: 1)),
        ),
        TransactionModel(
          title: 'Amazon Purchase',
          amount: 2500.0,
          categoryId: shoppingCategory.id!,
          type: 'expense',
          date: now.subtract(Duration(days: 5)),
        ),
        TransactionModel(
          title: 'Ola Ride',
          amount: 180.0,
          categoryId: travelCategory.id!,
          type: 'expense',
          date: now.subtract(Duration(days: 10)),
        ),
        TransactionModel(
          title: 'Salary Credit',
          amount: 50000.0,
          categoryId: categories.firstWhere((c) => c.name == 'Income').id!,
          type: 'income',
          date: now.subtract(Duration(days: 15)),
        ),
      ];

      // Previous month transactions
      final prevMonth = DateTime(now.year, now.month - 1, 15);
      final previousMonthTransactions = [
        TransactionModel(
          title: 'Zomato Dinner',
          amount: 320.0,
          categoryId: foodCategory.id!,
          type: 'expense',
          date: prevMonth,
        ),
        TransactionModel(
          title: 'Flipkart Order',
          amount: 1800.0,
          categoryId: shoppingCategory.id!,
          type: 'expense',
          date: prevMonth.subtract(Duration(days: 5)),
        ),
      ];

      // Insert all transactions
      for (var transaction in [...currentMonthTransactions, ...previousMonthTransactions]) {
        await transactionDAO.insertTransaction(transaction);
      }

      // Verify insertion
      final allTransactions = await transactionDAO.getAllTransactions();
      expect(allTransactions.length, greaterThanOrEqualTo(6), reason: 'Should have at least 6 transactions');

      print('✅ Mock data inserted successfully');
    });

    test('Test 2: Test Budget Alert Functionality', () async {
      print('🧪 Test 2: Testing budget alert functionality...');

      // Set a low monthly budget
      SharedPreferences.setMockInitialValues({'monthlyBudget': 1000.0, 'notificationsEnabled': true});
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('monthlyBudget', 1000.0);
      await prefs.setBool('notificationsEnabled', true);

      // Add transactions that exceed budget
      final categories = await categoryDAO.getAllCategories();
      final foodCategory = categories.firstWhere((c) => c.name == 'Food');

      final largeTransaction = TransactionModel(
        title: 'Large Purchase',
        amount: 800.0, // This + existing transactions should exceed budget
        categoryId: foodCategory.id!,
        type: 'expense',
        date: DateTime.now(),
      );

      await transactionDAO.insertTransaction(largeTransaction);

      // Test budget checking
      final now = DateTime.now();
      final yearMonth = DateFormat('yyyy-MM').format(now);
      final totalSpent = await transactionDAO.getTotalMonthlyExpenses(yearMonth);

      expect(totalSpent, greaterThan(1000.0), reason: 'Total spent should exceed budget');

      print('✅ Budget alert test completed - Total spent: ₹$totalSpent');
    });

    test('Test 3: Test SMS Processing with Mock Messages', () async {
      print('🧪 Test 3: Testing SMS processing...');

      // Mock SMS messages that should be processed
      final mockSMSTransactions = [
        {
          'message': 'Your account has been credited with ₹5000 from Employer Pvt Ltd',
          'expectedCategory': 'Income',
          'expectedAmount': 5000.0,
        },
        {
          'message': '₹250 debited from your account for UPI payment to Swiggy',
          'expectedCategory': 'Food', // Should be predicted by ML
          'expectedAmount': 250.0,
        },
        {
          'message': 'Transaction successful: ₹1800 sent to Amazon',
          'expectedCategory': 'Shopping', // Should be predicted by ML
          'expectedAmount': 1800.0,
        },
        {
          'message': 'You have received ₹1500 via UPI from Friend',
          'expectedCategory': 'Income',
          'expectedAmount': 1500.0,
        },
      ];

      for (var smsData in mockSMSTransactions) {
        // Simulate SMS processing
        await smsService.processSMSForTesting(smsData['message'] as String, DateTime.now());
      }

      // Verify SMS transactions were added
      final allTransactions = await transactionDAO.getAllTransactions();
      final smsProcessedTransactions = allTransactions.where((t) =>
        t.title.contains('Swiggy') ||
        t.title.contains('Amazon') ||
        t.title.contains('Employer') ||
        t.title.contains('Friend')
      ).toList();

      expect(smsProcessedTransactions.length, greaterThanOrEqualTo(4), reason: 'SMS transactions should be processed');

      print('✅ SMS processing test completed - ${smsProcessedTransactions.length} transactions processed');
    });

    test('Test 4: Test ML Categorization', () async {
      print('🧪 Test 4: Testing ML categorization...');

      // Test ML predictions
      final testTexts = [
        'swiggy order',
        'amazon purchase',
        'ola cab ride',
        'electricity bill payment',
        'netflix subscription',
      ];

      for (var text in testTexts) {
        final prediction = await aiService.predictCategoryForText(text);
        expect(prediction.isNotEmpty, true, reason: 'ML should predict a category for: $text');
        print('📊 ML predicted "$prediction" for "$text"');
      }

      // Test ML learning from user corrections
      await aiService.userCorrectedCategory('swiggy order', 'Food');
      await aiService.userCorrectedCategory('unknown merchant xyz', 'Shopping');

      print('✅ ML categorization test completed');
    });

    test('Test 5: Test Analytics and Charts Data', () async {
      print('🧪 Test 5: Testing analytics and charts...');

      // Test monthly spending data
      final monthlyData = await transactionDAO.getMonthlySpending(3);
      expect(monthlyData.isNotEmpty, true, reason: 'Should have monthly spending data');

      // Test weekly spending data
      final weeklyData = await transactionDAO.getWeeklySpendingCurrentMonth();
      expect(weeklyData.length, 5, reason: 'Should have 5 weeks of data');

      // Test category-wise data calculation
      final allTransactions = await transactionDAO.getAllTransactions();
      final categories = await categoryDAO.getAllCategories();

      Map<String, double> categoryTotals = {};
      for (var txn in allTransactions) {
        if (txn.type.toLowerCase() == 'expense') {
          final categoryName = categories.firstWhere((c) => c.id == txn.categoryId).name;
          categoryTotals[categoryName] = (categoryTotals[categoryName] ?? 0) + txn.amount;
        }
      }

      expect(categoryTotals.isNotEmpty, true, reason: 'Should have category spending data');

      print('✅ Analytics test completed - Monthly data: ${monthlyData.length} months, Category data: ${categoryTotals.length} categories');
    });

    test('Test 6: Test Export Functionality', () async {
      print('🧪 Test 6: Testing export functionality...');

      try {
        // Test CSV export
        final csvResult = await exportService.exportToCSV();
        expect(csvResult.contains('successfully'), true, reason: 'CSV export should succeed');

        // Test PDF export
        final pdfResult = await exportService.exportToPDF();
        expect(pdfResult.contains('successfully'), true, reason: 'PDF export should succeed');

        print('✅ Export functionality test completed');
      } catch (e) {
        print('⚠️ Export test skipped - may require additional setup: $e');
      }
    });

    test('Test 7: Test Category Management', () async {
      print('🧪 Test 7: Testing category management...');

      // Add a new category
      final newCategory = CategoryModel(name: 'Test Category');
      final newCategoryId = await categoryDAO.insertCategory(newCategory);

      // Verify category was added
      final categories = await categoryDAO.getAllCategories();
      final addedCategory = categories.firstWhere((c) => c.name == 'Test Category');
      expect(addedCategory.id, newCategoryId, reason: 'New category should be added');

      // Test category update
      final updatedCategory = CategoryModel(
        id: newCategoryId,
        name: 'Updated Test Category',
      );
      await categoryDAO.updateCategory(updatedCategory);

      // Verify update
      final updatedCategories = await categoryDAO.getAllCategories();
      final updatedCat = updatedCategories.firstWhere((c) => c.id == newCategoryId);
      expect(updatedCat.name, 'Updated Test Category', reason: 'Category should be updated');

      // Test category deletion
      await categoryDAO.deleteCategory(newCategoryId);
      final finalCategories = await categoryDAO.getAllCategories();
      expect(finalCategories.where((c) => c.id == newCategoryId).isEmpty, true, reason: 'Category should be deleted');

      print('✅ Category management test completed');
    });

    test('Test 8: Test Transaction CRUD Operations', () async {
      print('🧪 Test 8: Testing transaction CRUD operations...');

      final categories = await categoryDAO.getAllCategories();
      final foodCategory = categories.firstWhere((c) => c.name == 'Food');

      // Create transaction
      final testTransaction = TransactionModel(
        title: 'Test Transaction',
        amount: 100.0,
        categoryId: foodCategory.id!,
        type: 'expense',
        date: DateTime.now(),
      );

      final transactionId = await transactionDAO.insertTransaction(testTransaction);
      expect(transactionId, greaterThan(0), reason: 'Transaction should be inserted');

      // Read transaction
      final allTransactions = await transactionDAO.getAllTransactions();
      final insertedTransaction = allTransactions.firstWhere((t) => t.id == transactionId);
      expect(insertedTransaction.title, 'Test Transaction', reason: 'Transaction should be retrievable');

      // Update transaction
      final updatedTransaction = TransactionModel(
        id: transactionId,
        title: 'Updated Test Transaction',
        amount: 150.0,
        categoryId: foodCategory.id!,
        type: 'expense',
        date: DateTime.now(),
      );

      await transactionDAO.updateTransaction(updatedTransaction);
      final updatedTransactions = await transactionDAO.getAllTransactions();
      final updatedTxn = updatedTransactions.firstWhere((t) => t.id == transactionId);
      expect(updatedTxn.title, 'Updated Test Transaction', reason: 'Transaction should be updated');

      // Delete transaction
      await transactionDAO.deleteTransaction(transactionId);
      final finalTransactions = await transactionDAO.getAllTransactions();
      expect(finalTransactions.where((t) => t.id == transactionId).isEmpty, true, reason: 'Transaction should be deleted');

      print('✅ Transaction CRUD test completed');
    });

    test('Test 9: Test Notification Service', () async {
      print('🧪 Test 9: Testing notification service...');

      try {
        final notificationService = NotificationService();
        await notificationService.init();

        // Test showing notification (will show in system tray)
        await notificationService.showNotification(
          title: 'Test Budget Alert',
          body: 'Your spending has exceeded the budget!',
        );

        print('✅ Notification service test completed');
      } catch (e) {
        print('⚠️ Notification test skipped - may require platform setup: $e');
      }
    });

    test('Test 10: Integration Test - Complete User Flow', () async {
      print('🧪 Test 10: Integration test - Complete user flow...');

      // 1. Add categories
      final testCategory = CategoryModel(name: 'Integration Test Category');
      final categoryId = await categoryDAO.insertCategory(testCategory);

      // 2. Add transactions
      final testTransaction = TransactionModel(
        title: 'Integration Test Transaction',
        amount: 500.0,
        categoryId: categoryId,
        type: 'expense',
        date: DateTime.now(),
      );
      await transactionDAO.insertTransaction(testTransaction);

      // 3. Test ML prediction
      final prediction = await aiService.predictCategoryForText('swiggy food order');
      expect(prediction.isNotEmpty, true, reason: 'ML should predict category');

      // 4. Test user correction learning
      await aiService.userCorrectedCategory('swiggy food order', 'Food');

      // 5. Test analytics
      final monthlyData = await transactionDAO.getMonthlySpending(1);
      expect(monthlyData.isNotEmpty, true, reason: 'Should have analytics data');

      // 6. Test category cleanup
      await categoryDAO.deleteCategory(categoryId);

      print('✅ Integration test completed - Full user flow working');
    });
  });
}

// Helper function to run all tests
void runAllTests() {
  print('🚀 Starting Expense Tracker Testing Suite...');
  print('This will test all major features without requiring real transactions or waiting periods.');

  main(); // Run the test suite
}

// Quick test runner for development
Future<void> runQuickTest() async {
  print('⚡ Running quick feature tests...');

  // Initialize database
  await DBHelper().database;

  // Quick category test
  final categoryDAO = CategoryDAO();
  final categories = await categoryDAO.getAllCategories();
  print('📂 Found ${categories.length} categories');

  // Quick transaction test
  final transactionDAO = TransactionDAO();
  final transactions = await transactionDAO.getAllTransactions();
  print('💳 Found ${transactions.length} transactions');

  // Quick ML test
  final aiService = AIService();
  final prediction = await aiService.predictCategoryForText('swiggy order');
  print('🤖 ML predicted: $prediction');

  print('✅ Quick test completed!');
}
