# 🧪 Expense Tracker App - Testing Guide

This guide shows you how to test all features of your expense tracker app **without waiting for real transactions or monthly time periods**.

## 🎯 Problem Solved

Normally, testing expense tracker features requires:
- ⏰ Waiting 1 month for budget alerts
- 💳 Making real transactions for SMS testing
- 📊 Accumulating historical data for charts
- 🤖 Training ML with real usage patterns

**This testing suite eliminates all waiting periods!**

## 🚀 Quick Start

### Option 1: One-Command Testing (Recommended)
```bash
# Run comprehensive feature tests in seconds
dart run quick_test.dart
```

### Option 2: Full Flutter Test Suite
```bash
# Run complete test suite with detailed assertions
flutter test test_app_features.dart
```

### Option 3: Manual App Testing
```bash
# Run the app and use mock data features
flutter run
```

## 📋 What Gets Tested

| Feature | Test Method | Normal Wait Time | Our Test Time |
|---------|-------------|------------------|---------------|
| **Budget Alerts** | Mock spending data | 1 month | Instant |
| **SMS Processing** | Simulated SMS messages | Real transaction | Instant |
| **ML Categorization** | Pre-trained model + learning | User training | Instant |
| **Analytics Charts** | Historical mock data | Months of usage | Instant |
| **Export Features** | Generate CSV/PDF | Manual testing | Instant |
| **Database CRUD** | Create/read/update/delete | Manual operations | Instant |

## 🔍 Test Details

### 1. **Database & Categories** ✅
```dart
// Tests category management and database initialization
final categories = await categoryDAO.getAllCategories();
expect(categories.length, greaterThan(0));
```

### 2. **Mock Transaction Data** ✅
```dart
// Inserts realistic transactions for testing
TransactionModel(
  title: 'Swiggy Lunch',
  amount: 250.0,
  categoryId: foodCategory.id!,
  type: 'expense',
  date: DateTime.now().subtract(Duration(days: 1)),
);
```

### 3. **Budget Alert Simulation** ✅
```dart
// Tests budget exceeded logic without waiting
final totalSpent = await transactionDAO.getTotalMonthlyExpenses(yearMonth);
if (totalSpent > budget) {
  // Alert would trigger
}
```

### 4. **SMS Processing Simulation** ✅
```dart
// Tests SMS parsing with mock messages
await smsService.processSMSForTesting(
  '₹250 debited from your account for UPI payment to Swiggy',
  DateTime.now()
);
```

### 5. **ML Categorization** ✅
```dart
// Tests AI predictions and learning
final prediction = await aiService.predictCategoryForText('swiggy order');
// Expected: 'Food'

// Tests learning from user corrections
await aiService.userCorrectedCategory('swiggy order', 'Food');
```

### 6. **Analytics & Charts** ✅
```dart
// Tests monthly spending data
final monthlyData = await transactionDAO.getMonthlySpending(3);
// Returns: {'2024-01': 2500.0, '2024-02': 1800.0, ...}

// Tests weekly spending data
final weeklyData = await transactionDAO.getWeeklySpendingCurrentMonth();
// Returns: [500.0, 800.0, 1200.0, 300.0, 200.0]
```

### 7. **Export Functionality** ✅
```dart
// Tests CSV and PDF export
final csvResult = await exportService.exportToCSV();
final pdfResult = await exportService.exportToPDF();
```

### 8. **CRUD Operations** ✅
```dart
// Tests create, read, update, delete operations
final categoryId = await categoryDAO.insertCategory(testCategory);
final transactionId = await transactionDAO.insertTransaction(testTransaction);
// Update and delete operations...
```

## 🎮 Manual Testing Features

When you run `flutter run`, the app includes special testing features:

### **Mock Data Generator**
```dart
// Add this to any screen for instant mock data
Future<void> generateMockData() async {
  final categories = await CategoryDAO().getAllCategories();
  // Generate 50 random transactions across all categories
  // Perfect for testing charts and analytics
}
```

### **SMS Testing**
```dart
// Test SMS processing with custom messages
await SMSService().processSMSForTesting(
  "Your custom SMS message here",
  DateTime.now()
);
```

### **ML Testing**
```dart
// Test categorization with custom text
final prediction = await AIService().predictCategoryForText("custom merchant");
print("Predicted category: $prediction");
```

## 📊 Sample Test Output

```
🚀 Expense Tracker - Quick Feature Testing
==================================================

📊 Initializing database...

📂 Test 1: Category Management
   ✅ Found 6 categories
      - Food (ID: 1)
      - Groceries (ID: 2)
      - Shopping (ID: 3)
      - Travel (ID: 4)
      - Bills (ID: 5)
      - General (ID: 6)

💳 Test 2: Mock Transaction Data
   ✅ Inserted mock data. Total transactions: 6

🔔 Test 3: Budget Alert Simulation
   📊 Monthly budget: ₹500
   💰 Current spending: ₹1450.00
   ⚠️  Budget exceeded! Alert would trigger.

📱 Test 4: SMS Processing Simulation
   ✅ Processed: "Your account has been cred..."
   ✅ Processed: "₹150 debited from your acco..."
   ✅ Processed: "Transaction successful: ₹80..."
   📊 SMS transactions added: 3

🤖 Test 5: ML Categorization
   🤖 "swiggy order" → Predicted: Food
   📚 Learned: "swiggy order" → Food
   🤖 "amazon shopping" → Predicted: Shopping
   📚 Learned: "amazon shopping" → Shopping

📈 Test 6: Analytics & Charts
   📊 Monthly spending data: 2 months
   📅 Weekly spending data: 5 weeks
      2024-01: ₹1450.00
      2024-02: ₹0.00

💾 Test 7: Database CRUD Operations
   ➕ Added test category (ID: 7)
   💳 Added test transaction (ID: 7)
   ✏️  Updated transaction
   🗑️  Cleaned up test data

==================================================
🎉 All tests completed successfully!
✅ Your expense tracker app is working correctly.

📋 Test Summary:
   • Database: Working
   • Mock Data: Working
   • Budget Alerts: Working
   • SMS Processing: Working
   • ML Categorization: Working
   • Analytics: Working
   • CRUD Operations: Working
```

## 🛠️ Troubleshooting

### **Test Fails with Database Error**
```bash
# Clear app data and try again
flutter clean
flutter pub get
```

### **ML Model Not Working**
```dart
// Reset ML model
await MLService().clearModel();
// Reinitialize with training data
await MLService().loadModel();
```

### **SMS Processing Not Working**
```dart
// Check if SMS permission is granted
// For testing, use processSMSForTesting() method
```

### **Export Not Working**
```dart
// Check AndroidManifest.xml permissions
// Ensure external storage permission granted
```

## 🎯 Testing Checklist

- [ ] **Database**: SQLite tables created, categories loaded
- [ ] **Mock Data**: Transactions inserted with various categories
- [ ] **Budget Alerts**: Triggers when spending > budget
- [ ] **SMS Processing**: Parses amount, merchant, type from SMS
- [ ] **ML Categorization**: Predicts categories, learns from corrections
- [ ] **Analytics**: Monthly/weekly data calculated correctly
- [ ] **Charts**: Display real data instead of placeholders
- [ ] **Export**: CSV/PDF files generated and opened
- [ ] **CRUD Operations**: Create, read, update, delete working
- [ ] **UI Integration**: All screens display correct data

## 🚀 Production Readiness

After passing all tests, your app is ready for:

1. **Real SMS Processing**: Enable SMS permissions
2. **Live Budget Alerts**: Set realistic budgets
3. **Continuous ML Learning**: Improve predictions over time
4. **Data Export**: Backup and share financial data
5. **Analytics**: Track spending patterns

## 📞 Support

If tests fail:
1. Check console output for specific error messages
2. Verify all dependencies are installed (`flutter pub get`)
3. Ensure Android permissions are granted for testing
4. Try running individual test functions

**Happy Testing! 🧪✨**
