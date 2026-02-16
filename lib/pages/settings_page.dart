import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:expense_tracker/database/category_dao.dart';
import 'package:expense_tracker/database/models/category_model.dart';
import 'package:flutter/services.dart'; // for number keyboard input
import 'package:expense_tracker/services/export_service.dart';
import 'package:expense_tracker/services/ai_service.dart';

class SettingsPage extends StatefulWidget {
  final Function(bool) onThemeChanged;
  final bool smsReadingEnabled; // New incoming prop
  final Function(bool) onSmsReadingChanged; // New callback prop

  const SettingsPage({
    super.key,
    required this.onThemeChanged,
    required this.smsReadingEnabled,
    required this.onSmsReadingChanged,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool isDarkMode = false;
  bool notificationsEnabled = true;
  bool smsReadingEnabled = false; // local copy for toggle UI
  double monthlyBudget = 0.0; // NEW: budget storage

  final TextEditingController _budgetController =
      TextEditingController(); // NEW

  @override
  void initState() {
    super.initState();
    smsReadingEnabled = widget.smsReadingEnabled; // assign early here
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      isDarkMode = prefs.getBool('isDarkMode') ?? false;
      notificationsEnabled = prefs.getBool('notificationsEnabled') ?? true;
      monthlyBudget = prefs.getDouble('monthlyBudget') ?? 0.0; // load budget
      _budgetController.text = monthlyBudget > 0
          ? monthlyBudget.toString()
          : "";
    });
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    prefs.setBool('isDarkMode', isDarkMode);
    prefs.setBool('notificationsEnabled', notificationsEnabled);
    prefs.setBool('smsReadingEnabled', smsReadingEnabled);
    prefs.setDouble('monthlyBudget', monthlyBudget); // save budget
  }

  void _onSmsReadingChanged(bool value) async {
    if (value) {
      _showPrivacyPolicyAndRequestPermission();
    } else {
      setState(() {
        smsReadingEnabled = false;
      });
      await _saveSettings();
      widget.onSmsReadingChanged(false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("SMS reading disabled")));
    }
  }

  void _showPrivacyPolicyAndRequestPermission() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text("Privacy Policy"),
        content: const SingleChildScrollView(
          child: Text(
            "✅ Your privacy is 100% protected — this app works offline.\n\n"
            "We only read bank transaction SMS for expense tracking.\n"
            "- Data stays on your device, never sent to cloud.\n"
            "- No personal messages are read.\n"
            "- You can disable this anytime in settings.",
            style: TextStyle(fontSize: 14),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                smsReadingEnabled = false;
              });
              Navigator.pop(context);
            },
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              var sms = await Permission.sms.request();
              var phone = await Permission.phone.request();
              bool granted = sms.isGranted && phone.isGranted;
              if (granted) {
                setState(() {
                  smsReadingEnabled = true;
                });
                await _saveSettings();
                widget.onSmsReadingChanged(true);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("✅ SMS permission granted")),
                );
              } else {
                setState(() {
                  smsReadingEnabled = false;
                });
                await _saveSettings();
                widget.onSmsReadingChanged(false);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("❌ SMS permission denied")),
                );
              }
            },
            child: const Text("Agree & Continue"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Settings"), centerTitle: true),
      body: ListView(
        padding: EdgeInsets.all(16.w),
        children: [
          SwitchListTile(
            title: Text("Dark Mode", style: TextStyle(fontSize: 16.sp)),
            value: isDarkMode,
            onChanged: (value) {
              setState(() => isDarkMode = value);
              widget.onThemeChanged(value);
              _saveSettings();
            },
          ),
          SwitchListTile(
            title: Text(
              "Enable Notifications",
              style: TextStyle(fontSize: 16.sp),
            ),
            value: notificationsEnabled,
            onChanged: (value) {
              setState(() => notificationsEnabled = value);
              _saveSettings();
            },
          ),

          // NEW: Budget input
          ListTile(
            leading: const Icon(Icons.account_balance_wallet),
            title: Text("Monthly Budget", style: TextStyle(fontSize: 16.sp)),
            subtitle: TextField(
              controller: _budgetController,
              keyboardType: TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
              ],
              decoration: const InputDecoration(
                hintText: "Enter budget amount in ₹",
              ),
              onChanged: (value) {
                monthlyBudget = double.tryParse(value) ?? 0.0;
                _saveSettings();
              },
            ),
          ),

          const Divider(),

          SwitchListTile(
            title: Text(
              "Enable SMS Reading",
              style: TextStyle(fontSize: 16.sp),
            ),
            secondary: const Icon(Icons.sms),
            value: smsReadingEnabled,
            onChanged: _onSmsReadingChanged,
          ),

          const Divider(),

          ListTile(
            leading: const Icon(Icons.category),
            title: Text("Manage Categories", style: TextStyle(fontSize: 16.sp)),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ManageCategoriesPage(),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.download),
            title: Text(
              "Export Data (CSV/PDF)",
              style: TextStyle(fontSize: 16.sp),
            ),
            onTap: () => _showExportOptions(context),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text("About", style: TextStyle(fontSize: 16.sp)),
            onTap: () {
              showAboutDialog(
                context: context,
                applicationName: "Expense Tracker",
                applicationVersion: "1.0.0",
                applicationIcon: const Icon(Icons.account_balance_wallet),
                children: [
                  Text(
                    "This is a simple expense tracking app to help you manage your finances.",
                    style: TextStyle(fontSize: 14.sp),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  void _showExportOptions(BuildContext context) {
    final exportService = ExportService();

    showModalBottomSheet(
      context: context,
      builder: (context) => Wrap(
        children: [
          ListTile(
            leading: const Icon(Icons.table_chart),
            title: const Text("Export as CSV"),
            onTap: () async {
              Navigator.pop(context);
              try {
                final result = await exportService.exportToCSV();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(result)),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("Export failed: $e")),
                );
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf),
            title: const Text("Export as PDF"),
            onTap: () async {
              Navigator.pop(context);
              try {
                final result = await exportService.exportToPDF();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(result)),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("Export failed: $e")),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}

// Manage Categories page unchanged from your original code
class ManageCategoriesPage extends StatefulWidget {
  const ManageCategoriesPage({super.key});

  @override
  _ManageCategoriesPageState createState() => _ManageCategoriesPageState();
}

class _ManageCategoriesPageState extends State<ManageCategoriesPage> {
  final CategoryDAO _categoryDAO = CategoryDAO();
  List<CategoryModel> _categories = [];
  final TextEditingController _controller = TextEditingController();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchCategories();
  }

  Future<void> _fetchCategories() async {
    final categories = await _categoryDAO.getAllCategories();
    setState(() {
      _categories = categories;
      _isLoading = false;
    });
  }

  Future<void> _addCategory() async {
    final name = _controller.text.trim();
    if (name.isNotEmpty) {
      final newCategory = CategoryModel(name: name);
      await _categoryDAO.insertCategory(newCategory);

      // Notify AI service that a new category was added
      final aiService = AIService();
      await aiService.categoryAdded();

      _controller.clear();
      await _fetchCategories();
    }
  }

  void _editCategory(CategoryModel category) {
    final editController = TextEditingController(text: category.name);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Edit Category"),
        content: TextField(controller: editController),
        actions: [
          TextButton(
            onPressed: () async {
              final newName = editController.text.trim();
              if (newName.isNotEmpty) {
                final updatedCategory = CategoryModel(
                  id: category.id,
                  name: newName,
                  icon: category.icon,
                  color: category.color,
                );
                await _categoryDAO.updateCategory(updatedCategory);
                await _fetchCategories();
              }
              Navigator.pop(context);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  void _deleteCategory(CategoryModel category) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Delete Category"),
        content: const Text("Are you sure you want to delete this category?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              if (category.id != null) {
                await _categoryDAO.deleteCategory(category.id!);
                await _fetchCategories();
              }
              Navigator.pop(context);
            },
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text("Manage Categories")),
      body: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      labelText: "New Category",
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: _addCategory,
                ),
              ],
            ),
            SizedBox(height: 20.h),
            Expanded(
              child: _categories.isEmpty
                  ? Center(
                      child: Text(
                        "No categories found.",
                        style: TextStyle(fontSize: 16.sp),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _categories.length,
                      itemBuilder: (context, index) {
                        final category = _categories[index];
                        return ListTile(
                          title: Text(category.name),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit),
                                onPressed: () => _editCategory(category),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete),
                                onPressed: () => _deleteCategory(category),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
