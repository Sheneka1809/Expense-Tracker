import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:expense_tracker/database/category_dao.dart';
import 'package:expense_tracker/database/transaction_dao.dart';
import 'package:expense_tracker/database/models/category_model.dart';
import 'package:expense_tracker/database/models/transaction_model.dart';

class DashboardPage extends StatefulWidget {
  final Function onNavigateToTransactions;
  final bool smsReadingEnabled; // new flag
  final VoidCallback? onRefresh; // callback for when data should refresh

  DashboardPage({
    super.key,
    required this.onNavigateToTransactions,
    required this.smsReadingEnabled,
    this.onRefresh,
  });

  // Method to access the state for refreshing
  static _DashboardPageState? of(BuildContext context) {
    return context.findAncestorStateOfType<_DashboardPageState>();
  }

  @override
  _DashboardPageState createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final CategoryDAO _categoryDAO = CategoryDAO();
  final TransactionDAO _transactionDAO = TransactionDAO();

  List<TransactionModel> _transactions = [];
  List<CategoryModel> _categories = [];

  Map<String, double> _categoryData = {};
  double _totalSpent = 0;
  double _totalIncome = 0;

  @override
  void initState() {
    super.initState();
    _loadDataFromDB();
  }

  @override
  void didUpdateWidget(DashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Refresh data when widget updates (e.g., when SMS transaction is added)
    if (widget.onRefresh != null) {
      _loadDataFromDB();
    }
  }

  // Public method to refresh dashboard data
  void refreshDashboard() {
    _loadDataFromDB();
  }

  Future<void> _loadDataFromDB() async {
    final transactions = await _transactionDAO.getAllTransactions();
    final categories = await _categoryDAO.getAllCategories();

    Map<int, String> categoryIdToName = {
      for (var cat in categories) cat.id!: cat.name,
    };

    Map<String, double> categoryTotals = {};
    Map<String, double> expenseCategoryTotals = {}; // Only for expenses
    double totalSpent = 0;
    double totalIncome = 0;

    for (var txn in transactions) {
      String catName = categoryIdToName[txn.categoryId] ?? "Others";

      // Sum by category (all transactions)
      categoryTotals[catName] = (categoryTotals[catName] ?? 0) + txn.amount;

      // Sum spent/income based on txn.type
      if (txn.type.toLowerCase() == "expense") {
        totalSpent += txn.amount;
        // Only add expenses to spending categories
        expenseCategoryTotals[catName] = (expenseCategoryTotals[catName] ?? 0) + txn.amount;
      } else if (txn.type.toLowerCase() == "income") {
        totalIncome += txn.amount;
      }
    }

    setState(() {
      _transactions = transactions.reversed.take(5).toList(); // recent 5
      _categories = categories;
      _categoryData = expenseCategoryTotals; // Use only expense categories for spending display
      _totalSpent = totalSpent;
      _totalIncome = totalIncome;
    });
  }

  Future<void> _showAddTransactionDialog() async {
    final _titleController = TextEditingController();
    final _amountController = TextEditingController();
    int? selectedCategoryId;
    String selectedType = "expense";

    final categories = await _categoryDAO.getAllCategories();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Add Transaction"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: "Title"),
              ),
              TextField(
                controller: _amountController,
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: "Amount"),
              ),
              DropdownButtonFormField<int>(
                decoration: const InputDecoration(labelText: "Category"),
                items: categories.map((cat) {
                  return DropdownMenuItem<int>(
                    value: cat.id,
                    child: Text(cat.name),
                  );
                }).toList(),
                onChanged: (val) {
                  selectedCategoryId = val;
                },
                validator: (val) =>
                    val == null ? "Please select a category" : null,
              ),
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: "Type"),
                value: selectedType,
                items: const [
                  DropdownMenuItem(value: "expense", child: Text("Expense")),
                  DropdownMenuItem(value: "income", child: Text("Income")),
                ],
                onChanged: (val) {
                  if (val != null) selectedType = val;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
            },
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              final title = _titleController.text.trim();
              final amountStr = _amountController.text.trim();
              final categoryId = selectedCategoryId;

              if (title.isEmpty ||
                  amountStr.isEmpty ||
                  categoryId == null ||
                  double.tryParse(amountStr) == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Please fill all fields correctly"),
                  ),
                );
                return;
              }

              final amount = double.parse(amountStr);

              final newTransaction = TransactionModel(
                title: title,
                amount: amount,
                categoryId: categoryId,
                type: selectedType,
                date: DateTime.now(),
              );

              await _transactionDAO.insertTransaction(newTransaction);
              Navigator.pop(context);
              await _loadDataFromDB();
            },
            child: const Text("Add"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Sort and get top 3 categories by amount spent
    final topCategories = _categoryData.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!widget.smsReadingEnabled)
              Padding(
                padding: EdgeInsets.only(bottom: 16.h),
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade100,
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(color: Colors.orange.shade700),
                  ),
                  child: Text(
                    "⚠️ SMS reading is disabled. Please add transactions manually.",
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.orange.shade900,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),

            // Row for Total Spent and Total Income
            Row(
              children: [
                Expanded(
                  child: _buildSummaryCard(
                    title: "Total Spent This Month",
                    amount: "₹${_totalSpent.toStringAsFixed(0)}",
                    color: Colors.teal,
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: _buildSummaryCard(
                    title: "Total Income This Month",
                    amount: "₹${_totalIncome.toStringAsFixed(0)}",
                    color: Colors.green,
                  ),
                ),
              ],
            ),
            SizedBox(height: 20.h),

            // Top Spending Categories
            Text(
              "Top Spending Categories",
              style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 10.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: topCategories.take(3).map((entry) {
                return Expanded(
                  child: _buildCategoryCard(
                    category: entry.key,
                    amount: entry.value,
                  ),
                );
              }).toList(),
            ),
            SizedBox(height: 20.h),

            // Recent Transactions
            Text(
              "Recent Transactions",
              style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 10.h),

            // Show real transactions or a message if empty
            if (_transactions.isEmpty)
              Text("No recent transactions", style: TextStyle(fontSize: 14.sp))
            else
              ..._transactions.map((txn) {
                String categoryName = _categories
                    .firstWhere(
                      (cat) => cat.id == txn.categoryId,
                      orElse: () => CategoryModel(name: "Others"),
                    )
                    .name;
                return _transactionTile(
                  txn.title,
                  categoryName,
                  txn.type.toLowerCase() == "expense"
                      ? -txn.amount
                      : txn.amount,
                );
              }),

            // View All Transactions Button
            SizedBox(height: 10.h),
            Center(
              child: ElevatedButton(
                onPressed: () => widget.onNavigateToTransactions(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: 20.w,
                    vertical: 10.h,
                  ),
                ),
                child: Text(
                  "View All Transactions",
                  style: TextStyle(fontSize: 14.sp, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddTransactionDialog,
        child: const Icon(Icons.add),
        tooltip: "Add Transaction",
      ),
    );
  }

  // Summary Card Widget
  Widget _buildSummaryCard({
    required String title,
    required String amount,
    required Color color,
  }) {
    return Card(
      color: color,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(color: Colors.white70, fontSize: 14.sp),
            ),
            SizedBox(height: 5.h),
            Text(
              amount,
              style: TextStyle(
                color: Colors.white,
                fontSize: 22.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Category Card Widget
  Widget _buildCategoryCard({
    required String category,
    required double amount,
  }) {
    IconData iconData;
    Color iconColor;

    switch (category) {
      case 'Food':
        iconData = Icons.restaurant;
        iconColor = Colors.orange;
        break;
      case 'Travel':
        iconData = Icons.directions_car;
        iconColor = Colors.blue;
        break;
      case 'Shopping':
        iconData = Icons.shopping_bag;
        iconColor = Colors.purple;
        break;
      case 'Bills':
        iconData = Icons.receipt_long;
        iconColor = Colors.green;
        break;
      default:
        iconData = Icons.category;
        iconColor = Colors.teal;
    }

    return Card(
      color: Colors.blueGrey.shade50,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
      margin: EdgeInsets.symmetric(horizontal: 4.w),
      child: Padding(
        padding: EdgeInsets.all(12.w),
        child: Column(
          children: [
            Icon(iconData, size: 28.sp, color: iconColor),
            SizedBox(height: 8.h),
            Text(
              category,
              style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 4.h),
            Text(
              "₹${amount.toStringAsFixed(0)}",
              style: TextStyle(fontSize: 12.sp, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }

  // Transaction list tile
  Widget _transactionTile(String title, String category, double amount) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: TextStyle(fontSize: 14.sp)),
      subtitle: Text(category, style: TextStyle(fontSize: 12.sp)),
      trailing: Text(
        "₹${amount.toStringAsFixed(0)}",
        style: TextStyle(
          fontSize: 14.sp,
          color: amount < 0 ? Colors.red : Colors.green,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
