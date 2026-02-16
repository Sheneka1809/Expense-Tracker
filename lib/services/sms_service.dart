import 'package:expense_tracker/services/ai_service.dart';
import 'package:expense_tracker/database/models/transaction_model.dart';
import 'package:expense_tracker/database/transaction_dao.dart';
import 'package:expense_tracker/database/category_dao.dart';
import 'package:expense_tracker/database/models/category_model.dart';
import 'package:flutter/services.dart';

class SMSService {
  final AIService aiService = AIService();
  final TransactionDAO _transactionDAO = TransactionDAO();
  final CategoryDAO _categoryDAO = CategoryDAO();

  static const platform = MethodChannel('com.expense_tracker.sms');

  // Callback to refresh dashboard when new transaction is added
  VoidCallback? onTransactionAdded;

  /// Start listening to incoming SMS messages
  void startListening() {
    print("🔥 SMSService: Starting SMS listener...");
    platform.setMethodCallHandler((call) async {
      print("🔥 SMSService: Received method call: ${call.method}");
      if (call.method == 'onSmsReceived') {
        final String smsBody = call.arguments['body'];
        final int timestamp = call.arguments['timestamp'];
        print("🔥 SMSService: Processing SMS: $smsBody");
        final DateTime date = DateTime.fromMillisecondsSinceEpoch(timestamp);
        _processSMS(smsBody, date);
      }
    });

    // Start SMS listener on native side
    platform.invokeMethod('startSmsListener');
    print("🔥 SMSService: SMS listener started");
  }

  /// Parse SMS and save transaction (public for testing)
  Future<void> processSMSForTesting(String smsBody, DateTime date) async {
    await _processSMS(smsBody, date);
  }

  /// Parse SMS and save transaction
  Future<void> _processSMS(String smsBody, DateTime date) async {
  smsBody = smsBody.toLowerCase();

  // Only process UPI / payment related SMS - expanded keywords for better detection
  if (!(smsBody.contains("upi") ||
      smsBody.contains("credited") ||
      smsBody.contains("debited") ||
      smsBody.contains("paid") ||
      smsBody.contains("txn") ||
      smsBody.contains("transaction") ||
      smsBody.contains("transfer") ||
      smsBody.contains("sent") ||
      smsBody.contains("received"))) {
    print("🔥 SMSService: SMS ignored - no payment keywords found");
    return;
  }

  // Extract amount (₹xxxx.xx or Rs:xxx.xx)
  final amountRegex = RegExp(r'(?:₹|rs\.?|inr)[\s:]*(\d+(?:\.\d{1,2})?)');
  final amountMatch = amountRegex.firstMatch(smsBody);
  if (amountMatch == null) {
    print("🔥 SMSService: No amount found in SMS");
    return;
  }
  double amount = double.tryParse(amountMatch.group(1)!) ?? 0.0;
  print("🔥 SMSService: Extracted amount: ₹$amount");

  // Determine type: credited = income, everything else = expense
  String type = smsBody.contains("credited") ? "income" : "expense";

  // Extract merchant/receiver details
  String merchant = "Unknown";

  if (type == "income") {
    // For income, try to extract sender
    final senderRegex = RegExp(r'(?:from|by)\s+([a-zA-Z0-9\s]+)');
    final senderMatch = senderRegex.firstMatch(smsBody);
    if (senderMatch != null) {
      merchant = senderMatch.group(1)!.trim();
    } else {
      merchant = "Income";
    }
  } else {
    // For expenses (debit transactions)
    if (smsBody.contains("debited")) {
      // Check if there's a receiver (transfer) or not (cash withdrawal)
      final receiverRegex = RegExp(r'(?:to|at|for)\s+([a-zA-Z0-9\s]+)');
      final accountRegex = RegExp(r'(?:a/c|account)\s+([a-zA-Z0-9\s]+)');

      final receiverMatch = receiverRegex.firstMatch(smsBody);
      final accountMatch = accountRegex.firstMatch(smsBody);

      if (receiverMatch != null || accountMatch != null) {
        // Has receiver - it's a transfer
        merchant = receiverMatch?.group(1)?.trim() ?? accountMatch?.group(1)?.trim() ?? "Transfer";
      } else {
        // No receiver mentioned - it's a cash withdrawal
        merchant = "Cash Withdrawal";
      }
    } else {
      // Other expense types (UPI, paid, etc.)
      final merchantRegex = RegExp(r'(?:to|at|for)\s+([a-zA-Z0-9\s]+)');
      final merchantMatch = merchantRegex.firstMatch(smsBody);
      if (merchantMatch != null) {
        merchant = merchantMatch.group(1)!.trim();
      }
    }
  }

  // Categorization logic: Check for "credited" keyword first, then ML prediction
  String categoryName;
  if (smsBody.contains("credited")) {
    categoryName = "Income";
  } else {
    // Use ML prediction for all non-credited transactions
    categoryName = await aiService.predictCategoryForText(merchant);
  }

  // Ensure category exists in DB
  int categoryId = await _ensureCategoryExists(categoryName);

  // Save transaction to DB
  TransactionModel transaction = TransactionModel(
    title: merchant,
    categoryId: categoryId,
    amount: amount,
    date: date,
    type: type,
  );

  print("💾 Inserting transaction: ${transaction.toString()}");
  await _transactionDAO.insertTransaction(transaction);
  print("✅ Transaction inserted!");

  // Notify dashboard to refresh
  if (onTransactionAdded != null) {
    onTransactionAdded!();
  }
}

/// Ensure category exists in DB and return its ID
// Future<int> _ensureCategoryExists(String categoryName) async {
//   final categoryDAO = CategoryDAO();
//   final existingCategory = await categoryDAO.getCategoryByName(categoryName);

//   if (existingCategory != null) {
//     return existingCategory.id!;
//   } else {
//     return await categoryDAO.insertCategory(
//       CategoryModel(name: categoryName),
//     );
//   }
// }


  /// Ensure category exists in DB, return its ID
  Future<int> _ensureCategoryExists(String categoryName) async {
    CategoryModel? existing = await _categoryDAO.getCategoryByName(categoryName);

    if (existing != null) {
      return existing.id!;
    } else {
      // Create new category
      CategoryModel newCategory = CategoryModel(
        name: categoryName,
        icon: "💳", // default icon, you can customize later
      );
      int newId = await _categoryDAO.insertCategory(newCategory);
      return newId;
    }
  }
}
