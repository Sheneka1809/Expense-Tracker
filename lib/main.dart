import 'package:expense_tracker/database/db_helper.dart';
import 'package:expense_tracker/pages/dashboard_page.dart';
import 'package:expense_tracker/pages/insights_page.dart';
import 'package:expense_tracker/pages/settings_page.dart';
import 'package:expense_tracker/pages/transaction_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:expense_tracker/services/notification_service.dart'; // NEW
import 'package:expense_tracker/services/sms_service.dart'; // NEW
import 'package:permission_handler/permission_handler.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/expense _tracker _logo.png',
              width: 70,
              height: 70,
            ),
            const SizedBox(width: 20),
            const Text(
              'LocalLedger',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize the database
  await DBHelper().database;

  // Initialize notifications
  await NotificationService().init(); // NEW

  // Load theme preference before app start
  final prefs = await SharedPreferences.getInstance();
  final isDarkMode = prefs.getBool('isDarkMode') ?? false;

  runApp(ExpenseTrackerApp(isDarkMode: isDarkMode));
}

class ExpenseTrackerApp extends StatefulWidget {
  final bool isDarkMode;

  const ExpenseTrackerApp({super.key, required this.isDarkMode});

  @override
  _ExpenseTrackerAppState createState() => _ExpenseTrackerAppState();
}

class _ExpenseTrackerAppState extends State<ExpenseTrackerApp> {
  bool _isDarkMode = false;

  @override
  void initState() {
    super.initState();
    _isDarkMode = widget.isDarkMode;
  }

  void _onThemeChanged(bool isDark) async {
    setState(() {
      _isDarkMode = isDark;
    });
    final prefs = await SharedPreferences.getInstance();
    prefs.setBool('isDarkMode', isDark);
  }

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(360, 760),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _isDarkMode
              ? ThemeData.dark().copyWith(primaryColor: Colors.teal)
              : ThemeData.light().copyWith(primaryColor: Colors.teal),
          home: RootWidget(
            isDarkMode: _isDarkMode,
            onThemeChanged: _onThemeChanged,
          ),
        );
      },
    );
  }
}

class RootWidget extends StatefulWidget {
  final bool isDarkMode;
  final Function(bool) onThemeChanged;

  const RootWidget({
    super.key,
    required this.isDarkMode,
    required this.onThemeChanged,
  });

  @override
  _RootWidgetState createState() => _RootWidgetState();
}

class _RootWidgetState extends State<RootWidget> {
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _showSplash = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showSplash) {
      return const SplashScreen();
    } else {
      return HomeWrapper(
        isDarkMode: widget.isDarkMode,
        onThemeChanged: widget.onThemeChanged,
      );
    }
  }
}

class HomeWrapper extends StatefulWidget {
  final bool isDarkMode;
  final Function(bool) onThemeChanged;

  const HomeWrapper({
    super.key,
    required this.isDarkMode,
    required this.onThemeChanged,
  });

  @override
  State<HomeWrapper> createState() => _HomeWrapperState();
}

class _HomeWrapperState extends State<HomeWrapper> {
  final SMSService smsService = SMSService(); // SMSService instance
  int _selectedIndex = 0;
  bool _smsReadingEnabled = false;

  // Callback to refresh dashboard
  VoidCallback? _dashboardRefreshCallback;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkFirstLaunch();
    });
  }

  Future<void> _checkFirstLaunch() async {
    final prefs = await SharedPreferences.getInstance();
    bool isFirstLaunch = prefs.getBool('isFirstLaunch') ?? true;
    if (isFirstLaunch && mounted) {
      _showPrivacyPolicyAndRequestPermission(prefs);
    }
    bool enabled = prefs.getBool('smsReadingEnabled') ?? false;
    if (mounted) {
      setState(() {
        _smsReadingEnabled = enabled;
      });
      if (enabled) {
        // Set up the refresh callback for when SMS transactions are added
        smsService.onTransactionAdded = () {
          // This will be called when a new transaction is added via SMS
          // The dashboard will refresh automatically
          if (_dashboardRefreshCallback != null) {
            _dashboardRefreshCallback!();
          }
        };
        smsService.startListening(); // for new SMS
        // await smsService.readPastSMS(); // process existing SMS this month
      }
    }
  }

  void _showPrivacyPolicyAndRequestPermission(SharedPreferences prefs) {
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
            onPressed: () async {
              await prefs.setBool('isFirstLaunch', false);
              await prefs.setBool('smsReadingEnabled', false);
              Navigator.pop(context);
            },
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              await prefs.setBool('isFirstLaunch', false);
              Navigator.pop(context);
              await _requestSMSPermission(prefs);
            },
            child: const Text("Agree & Continue"),
          ),
        ],
      ),
    );
  }

  Future<void> _requestSMSPermission(SharedPreferences prefs) async {
    var sms = await Permission.sms.request();
    var phone = await Permission.phone.request();
    var notification = await Permission.notification.request();
    bool? granted = sms.isGranted;
    if (granted == true) {
      await prefs.setBool('smsReadingEnabled', true);
      if (mounted) {
        setState(() {
          _smsReadingEnabled = true;
        });
        smsService.startListening(); // Start listening to new SMS messages
        // await smsService.readPastSMS(); // Read past SMS from this month only
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("✅ SMS permission granted")),
        );
      }
    } else {
      await prefs.setBool('smsReadingEnabled', false);
      if (mounted) {
        setState(() {
          _smsReadingEnabled = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("❌ SMS permission denied")),
        );
      }
    }
  }

  void _onSmsReadingChanged(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('smsReadingEnabled', enabled);
    setState(() {
      _smsReadingEnabled = enabled;
    });
    if (enabled) {
      smsService.startListening();
    }
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Set up dashboard refresh callback
    _dashboardRefreshCallback = () {
      // This will trigger a refresh of the dashboard page
      setState(() {});
    };

    final List<Widget> _pages = [
      DashboardPage(
        onNavigateToTransactions: () => _onItemTapped(1),
        smsReadingEnabled: _smsReadingEnabled,
        onRefresh: _dashboardRefreshCallback,
      ),
      TransactionsPage(smsReadingEnabled: _smsReadingEnabled),
      const InsightsPage(),
      SettingsPage(
        onThemeChanged: widget.onThemeChanged,
        smsReadingEnabled: _smsReadingEnabled,
        onSmsReadingChanged: _onSmsReadingChanged,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text('LocalLedger', style: TextStyle(fontSize: 20.sp)),
        centerTitle: true,
      ),
      body: _pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _selectedIndex,
        selectedItemColor: Colors.teal,
        unselectedItemColor: Colors.grey,
        onTap: _onItemTapped,
        iconSize: 22.sp,
        selectedFontSize: 14.sp,
        unselectedFontSize: 12.sp,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Dashboard'),
          BottomNavigationBarItem(
            icon: Icon(Icons.list),
            label: 'Transactions',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart),
            label: 'Insights',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
