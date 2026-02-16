import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:expense_tracker/database/category_dao.dart';
import 'package:expense_tracker/database/transaction_dao.dart';
import 'package:expense_tracker/database/models/category_model.dart';
import 'package:expense_tracker/database/models/transaction_model.dart';

class InsightsPage extends StatefulWidget {
  const InsightsPage({super.key});

  @override
  _InsightsPageState createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  final TransactionDAO _transactionDAO = TransactionDAO();
  final CategoryDAO _categoryDAO = CategoryDAO();

  Map<String, double> _categoryData = {};
  Map<String, double> _monthlyData = {};
  List<double> _weeklyData = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadInsightsData();
  }

  Future<void> _loadInsightsData() async {
    final transactions = await _transactionDAO.getAllTransactions();
    final categories = await _categoryDAO.getAllCategories();

    final categoryIdToName = { for (var c in categories) c.id!: c.name };

    Map<String, double> catData = {};
    for (var txn in transactions) {
      if (txn.type.toLowerCase() == "expense") {
        final catName = categoryIdToName[txn.categoryId] ?? "Others";
        catData[catName] = (catData[catName] ?? 0) + txn.amount;
      }
    }

    // Load monthly and weekly data
    final monthlyData = await _transactionDAO.getMonthlySpending(3); // Last 3 months
    final weeklyData = await _transactionDAO.getWeeklySpendingCurrentMonth();

    setState(() {
      _categoryData = catData;
      _monthlyData = monthlyData;
      _weeklyData = weeklyData;
      _isLoading = false;
    });
  }

  String _getMonthName(int month) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return months[month - 1];
  }

  List<BarChartGroupData> _buildBarGroups() {
    final colors = [Colors.teal, Colors.orange, Colors.blue];
    return _monthlyData.entries.toList().asMap().entries.map((entry) {
      final index = entry.key;
      final amount = entry.value.value;
      return BarChartGroupData(
        x: index,
        barRods: [
          BarChartRodData(
            toY: amount,
            color: colors[index % colors.length],
          ),
        ],
      );
    }).toList();
  }

  List<FlSpot> _buildLineSpots() {
    return _weeklyData.asMap().entries.map((entry) {
      return FlSpot(entry.key.toDouble(), entry.value);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Spending Insights",
              style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 20.h),

            // Pie Chart - Category Summary
            Text(
              "Category Summary",
              style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 10.h),
            SizedBox(
              height: 250.h,
              child: PieChart(
                PieChartData(
                  sections: _buildPieSections(),
                  centerSpaceRadius: 40.r,
                  sectionsSpace: 2.w,
                ),
              ),
            ),

            SizedBox(height: 30.h),
            Text(
              "Monthly Spending Trend",
              style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 20.h),
            SizedBox(
              height: 250.h,
              child: BarChart(
                BarChartData(
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false), // Hide y-axis labels
                    ),
                    rightTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false), // Hide right y-axis labels
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, _) {
                          final months = _monthlyData.keys.toList();
                          if (value.toInt() < months.length) {
                            final monthStr = months[value.toInt()];
                            final date = DateTime.parse('$monthStr-01');
                            final monthName = _getMonthName(date.month);
                            return Text(monthName, style: TextStyle(fontSize: 10.sp));
                          }
                          return Text("");
                        },
                      ),
                    ),
                  ),
                  barGroups: _buildBarGroups(),
                ),
              ),
            ),

            SizedBox(height: 30.h),
            Text(
              "Weekly Trend (Current Month)",
              style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 20.h),
            Container(
              height: 250.h,
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
              child: LineChart(
                LineChartData(
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: false, // Hide y-axis labels
                      ),
                    ),
                    rightTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: false, // Hide right y-axis labels
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 1, // Show label for every integer value
                        getTitlesWidget: (value, _) {
                          int intValue = value.toInt();
                          // Only show labels for valid week indices (0-4)
                          if (intValue >= 0 && intValue < _weeklyData.length) {
                            return Text("Week ${intValue + 1}", style: TextStyle(fontSize: 10.sp));
                          }
                          return Text("");
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: _buildLineSpots(),
                      isCurved: true,
                      color: Colors.teal,
                      barWidth: 3,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, percent, barData, index) {
                          return FlDotCirclePainter(
                            radius: 4,
                            color: Colors.teal,
                            strokeWidth: 1,
                            strokeColor: Colors.white,
                          );
                        },
                      ),
                    ),
                  ],
                  lineTouchData: LineTouchData(enabled: false),
                  extraLinesData: ExtraLinesData(horizontalLines: []),
                  showingTooltipIndicators: [],
                ),
              ),
            ),

            SizedBox(height: 10.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: _weeklyData.map((amount) {
                return Text(
                  "₹${amount.toStringAsFixed(0)}",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12.sp,
                    color: Colors.teal,
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  List<PieChartSectionData> _buildPieSections() {
    final List<Color> colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
    ];

    final total = _categoryData.values.fold(0.0, (a, b) => a + b);

    int i = 0;
    return _categoryData.entries.map((entry) {
      final value = entry.value;
      final percentage = total > 0 ? (value / total * 100).toStringAsFixed(1) : '0';

      return PieChartSectionData(
        color: colors[i++ % colors.length],
        value: value,
        title: '$percentage%',
        radius: 60.r,
        titleStyle: TextStyle(
          fontSize: 14.sp,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      );
    }).toList();
  }
}
