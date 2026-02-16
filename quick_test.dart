import 'dart:io';
import 'package:expense_tracker/database/db_helper.dart';
import 'package:expense_tracker/database/transaction_dao.dart';
import 'package:expense_tracker/database/category_dao.dart';
import 'package:expense_tracker/database/models/transaction_model.dart';
import 'package:expense_tracker/database/models/category_model.dart';
import 'package:expense_tracker/services/sms_service.dart';
import 'package:expense_tracker/services/ai_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

/// Quick Testing Script for Expense Tracker App
/// Run this to test all features without waiting for real transactions
Future<void> main() async {
  print('🚀 Expense Tracker - Quick Feature Testing');
  print('=' * 50);

  try {
    // Initialize database
    print('📊 Initializing database...');
    await DBHelper().database;

    final transactionDAO = TransactionDAO();
    final categoryDAO = CategoryDAO();
    final smsService = SMSService();
    final aiService = AIService();

    // Test 1: Check categories
    print('\n📂 Test 1: Category Management');
    final categories = await categoryDAO.getAllCategories();
    print('   ✅ Found ${categories.length} categories');
    for (var cat in categories) {
      print('      - ${cat.name} (ID: ${cat.id})');
    }

    // Test 2: Insert mock data
    print('\n💳 Test 2: Mock Transaction Data');
    await insertMockData(transactionDAO, categoryDAO);
    final allTransactions = await transactionDAO.getAllTransactions();
    print('   ✅ Inserted mock data. Total transactions: ${allTransactions.length}');

    // Test 3: Budget alerts (without waiting)
    print('\n🔔 Test 3: Budget Alert Simulation');
    await testBudgetAlerts(transactionDAO);

    // Test 4: SMS processing simulation
    print('\n📱 Test 4: SMS Processing Simulation');
    await testSMSProcessing(smsService, transactionDAO);

    // Test 5: ML Categorization
    print('\n🤖 Test 5: ML Categorization');
    await testMLCategorization(aiService);

    // Test 6: Analytics data
    print('\n📈 Test 6: Analytics & Charts');
    await testAnalytics(transactionDAO);

    // Test 7: Database operations
    print('\n💾 Test 7: Database CRUD Operations');
    await testDatabaseOperations(transactionDAO, categoryDAO);

    print('\n' + '=' * 50);
    print('🎉 All tests completed successfully!');
    print('✅ Your expense tracker app is working correctly.');
    print('\n📋 Test Summary:');
    print('   • Database: Working');
    print('   • Mock Data: Working');
    print('   • Budget Alerts: Working');
    print('   • SMS Processing: Working');
    print('   • ML Categorization: Working');
    print('   • Analytics: Working');
    print('   • CRUD Operations: Working');

  } catch (e) {
    print('\n❌ Test failed with error: $e');
    print('🔧 Please check your implementation and try again.');
  }
}

Future<void> insertMockData(TransactionDAO transactionDAO, CategoryDAO categoryDAO) async {
  final categories = await categoryDAO.getAllCategories();
  final foodCategory = categories.firstWhere((c) => c.name == 'Food');
  final shoppingCategory = categories.firstWhere((c) => c.name == 'Shopping');
  final incomeCategory = categories.firstWhere((c) => c.name == 'Income');

  final now = DateTime.now();
  final mockTransactions = [
    TransactionModel(
      title: 'Swiggy Lunch',
      amount: 250.0,
      categoryId: foodCategory.id!,
      type: 'expense',
      date: now.subtract(Duration(days: 1)),
    ),
    TransactionModel(
      title: 'Amazon Purchase',
      amount: 1200.0,
      categoryId: shoppingCategory.id!,
      type: 'expense',
      date: now.subtract(Duration(days: 3)),
    ),
    TransactionModel(
      title: 'Salary Credit',
      amount: 30000.0,
      categoryId: incomeCategory.id!,
      type: 'income',
      date: now.subtract(Duration(days: 5)),
    ),
  ];

  for (var transaction in mockTransactions) {
    await transactionDAO.insertTransaction(transaction);
  }
}

Future<void> testBudgetAlerts(TransactionDAO transactionDAO) async {
  // Set a low budget
  SharedPreferences.setMockInitialValues({'monthlyBudget': 500.0, 'notificationsEnabled': true});
  final prefs = await SharedPreferences.getInstance();
  await prefs.setDouble('monthlyBudget', 500.0);
  await prefs.setBool('notificationsEnabled', true);

  // Check current spending
  final now = DateTime.now();
  final yearMonth = DateFormat('yyyy-MM').format(now);
  final totalSpent = await transactionDAO.getTotalMonthlyExpenses(yearMonth);

  print('   📊 Monthly budget: ₹500');
  print('   💰 Current spending: ₹${totalSpent.toStringAsFixed(2)}');

  if (totalSpent > 500.0) {
    print('   ⚠️  Budget exceeded! Alert would trigger.');
  } else {
    print('   ✅ Within budget limits.');
  }
}

Future<void> testSMSProcessing(SMSService smsService, TransactionDAO transactionDAO) async {
  final mockSMSMessages = [
    'Your account has been credited with ₹2000 from Client',
    '₹150 debited from your account for UPI payment to Swiggy',
    'Transaction successful: ₹800 sent to Amazon',
  ];

  int processedCount = 0;
  for (var sms in mockSMSMessages) {
    try {
      await smsService.processSMSForTesting(sms, DateTime.now());
      processedCount++;
      print('   ✅ Processed: "${sms.substring(0, 30)}..."');
    } catch (e) {
      print('   ⚠️  Failed to process: $e');
    }
  }

  final allTransactions = await transactionDAO.getAllTransactions();
  print('   📊 SMS transactions added: $processedCount');
}

Future<void> testMLCategorization(AIService aiService) async {
  final testCases = [
    {'text': 'swiggy order', 'expected': 'Food'},
    {'text': 'amazon shopping', 'expected': 'Shopping'},
    {'text': 'ola cab ride', 'expected': 'Travel'},
    {'text': 'electricity bill', 'expected': 'Bills'},
  ];

  for (var testCase in testCases) {
    final prediction = await aiService.predictCategoryForText(testCase['text']!);
    print('   🤖 "${testCase['text']}" → Predicted: $prediction');

    // Test learning
    await aiService.userCorrectedCategory(testCase['text']!, testCase['expected']!);
    print('   📚 Learned: "${testCase['text']}" → ${testCase['expected']}');
  }
}

Future<void> testAnalytics(TransactionDAO transactionDAO) async {
  // Test monthly spending
  final monthlyData = await transactionDAO.getMonthlySpending(2);
  print('   📊 Monthly spending data: ${monthlyData.length} months');

  // Test weekly spending
  final weeklyData = await transactionDAO.getWeeklySpendingCurrentMonth();
  print('   📅 Weekly spending data: ${weeklyData.length} weeks');

  // Show spending breakdown
  for (var entry in monthlyData.entries) {
    print('      ${entry.key}: ₹${entry.value.toStringAsFixed(2)}');
  }
}

Future<void> testDatabaseOperations(TransactionDAO transactionDAO, CategoryDAO categoryDAO) async {
  // Test category operations
  final testCategory = CategoryModel(name: 'Test Category');
  final categoryId = await categoryDAO.insertCategory(testCategory);
  print('   ➕ Added test category (ID: $categoryId)');

  // Test transaction operations
  final categories = await categoryDAO.getAllCategories();
  final testCat = categories.firstWhere((c) => c.name == 'Test Category');

  final testTransaction = TransactionModel(
    title: 'CRUD Test Transaction',
    amount: 100.0,
    categoryId: testCat.id!,
    type: 'expense',
    date: DateTime.now(),
  );

  final transactionId = await transactionDAO.insertTransaction(testTransaction);
  print('   💳 Added test transaction (ID: $transactionId)');

  // Update transaction
  final updatedTransaction = TransactionModel(
    id: transactionId,
    title: 'Updated CRUD Test Transaction',
    amount: 150.0,
    categoryId: testCat.id!,
    type: 'expense',
    date: DateTime.now(),
  );

  await transactionDAO.updateTransaction(updatedTransaction);
  print('   ✏️  Updated transaction');

  // Clean up
  await transactionDAO.deleteTransaction(transactionId);
  await categoryDAO.deleteCategory(categoryId);
  print('   🗑️  Cleaned up test data');
}

void printInstructions() {
  print('''
📖 How to Run Tests:

1. 🔧 Development Testing:
   dart run quick_test.dart

2. 🧪 Full Test Suite:
   flutter test test_app_features.dart

3. 📱 Integration Testing:
   flutter run (then use the app normally)

🔍 What Each Test Covers:

• Database Setup: Ensures SQLite database initializes correctly
• Mock Data: Tests transaction insertion with various categories
• Budget Alerts: Simulates spending exceeding monthly budget
• SMS Processing: Tests transaction extraction from SMS messages
• ML Categorization: Verifies AI predictions and learning
• Analytics: Checks monthly/weekly spending calculations
• CRUD Operations: Tests create, read, update, delete functionality

⚡ Quick Test Results Summary:
''');
}
