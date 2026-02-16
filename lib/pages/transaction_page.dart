import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:expense_tracker/database/category_dao.dart';
import 'package:expense_tracker/database/transaction_dao.dart';
import 'package:expense_tracker/database/models/category_model.dart';
import 'package:expense_tracker/database/models/transaction_model.dart';
import 'package:expense_tracker/services/ai_service.dart'; // ✅ Added
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:expense_tracker/services/notification_service.dart'; // NEW

class TransactionsPage extends StatefulWidget {
  final bool smsReadingEnabled;

  const TransactionsPage({super.key, required this.smsReadingEnabled});

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  final TransactionDAO _transactionDAO = TransactionDAO();
  final CategoryDAO _categoryDAO = CategoryDAO();
  final AIService _aiService = AIService(); // ✅ Added

  List<TransactionModel> _transactions = [];
  Map<int, String> _categoryNames = {};
  bool _isLoading = true;
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    final categories = await _categoryDAO.getAllCategories();
    final transactions = await _transactionDAO.getAllTransactions();

    setState(() {
      _categoryNames = {for (var c in categories) c.id!: c.name};
      _transactions = transactions;
      _isLoading = false;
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
            onPressed: () => Navigator.pop(context),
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

              // ✅ Train model with user-added transaction
              final categoryName = categories
                  .firstWhere((c) => c.id == categoryId)
                  .name;
              await _aiService.userCorrectedCategory(title, categoryName);

              // ✅ Budget check & notify
              if (selectedType == "expense") {
                await _checkAndNotifyBudget();
              }

              Navigator.pop(context);
              await _fetchData();
            },
            child: const Text("Add"),
          ),
        ],
      ),
    );
  }

  Future<void> _checkAndNotifyBudget() async {
    final prefs = await SharedPreferences.getInstance();
    final notificationsEnabled =
        prefs.getBool('notificationsEnabled') ?? false;
    final budget = prefs.getDouble('monthlyBudget') ?? 0.0;

    if (!notificationsEnabled || budget <= 0) return;

    final now = DateTime.now();
    final yearMonth = DateFormat('yyyy-MM').format(now);
    final totalSpent =
        await _transactionDAO.getTotalMonthlyExpenses(yearMonth);

    if (totalSpent > budget) {
      await NotificationService().showNotification(
        title: "Budget Exceeded",
        body:
            "You've spent ₹${totalSpent.toStringAsFixed(2)}, exceeding your budget of ₹${budget.toStringAsFixed(2)}.",
      );
    }
  }

  Future<void> _showEditCategoryDialog(TransactionModel tx) async {
    int? selectedCategoryId = tx.categoryId;
    final categories = await _categoryDAO.getAllCategories();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Edit Category"),
        content: DropdownButtonFormField<int>(
          value: selectedCategoryId,
          items: categories.map((cat) {
            return DropdownMenuItem<int>(value: cat.id, child: Text(cat.name));
          }).toList(),
          onChanged: (val) {
            selectedCategoryId = val;
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              if (selectedCategoryId != null &&
                  selectedCategoryId != tx.categoryId) {
                await _transactionDAO.updateTransactionCategory(
                  tx.id!,
                  selectedCategoryId!,
                );

                // ✅ Retrain model with correction
                final categoryName = categories
                    .firstWhere((c) => c.id == selectedCategoryId)
                    .name;
                await _aiService.userCorrectedCategory(tx.title, categoryName);

                await _fetchData();
              }
              Navigator.pop(context);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredTransactions = _transactions.where((tx) {
      final titleLower = tx.title.toLowerCase();
      final categoryLower = _categoryNames[tx.categoryId]?.toLowerCase() ?? "";
      final searchLower = _searchQuery.toLowerCase();
      return titleLower.contains(searchLower) ||
          categoryLower.contains(searchLower);
    }).toList();

    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      body: Padding(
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
            TextField(
              decoration: InputDecoration(
                hintText: "Search transactions...",
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                });
              },
            ),
            SizedBox(height: 20.h),
            Expanded(
              child: filteredTransactions.isEmpty
                  ? Center(
                      child: Text(
                        "No transactions found.",
                        style: TextStyle(fontSize: 16.sp),
                      ),
                    )
                  : ListView.builder(
                      itemCount: filteredTransactions.length,
                      itemBuilder: (context, index) {
                        final tx = filteredTransactions[index];
                        final categoryName =
                            _categoryNames[tx.categoryId] ?? "Unknown";

                        return Card(
                          child: ListTile(
                            title: Text(tx.title),
                            subtitle: Text(categoryName),
                            trailing: Text(
                              "₹${tx.amount}",
                              style: TextStyle(
                                color: tx.amount < 0
                                    ? Colors.red
                                    : Colors.green,
                              ),
                            ),
                            onTap: () =>
                                _showEditCategoryDialog(tx), // ✅ edit category
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddTransactionDialog,
        child: const Icon(Icons.add),
      ),
    );
  }
}
