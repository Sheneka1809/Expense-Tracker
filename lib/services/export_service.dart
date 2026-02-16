import 'dart:io';
import 'package:csv/csv.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import 'package:intl/intl.dart';
import 'package:expense_tracker/database/transaction_dao.dart';
import 'package:expense_tracker/database/category_dao.dart';
import 'package:expense_tracker/database/models/transaction_model.dart';

class ExportService {
  final TransactionDAO _transactionDAO = TransactionDAO();
  final CategoryDAO _categoryDAO = CategoryDAO();

  Future<String> exportToCSV() async {
    try {
      // Get all transactions and categories
      final transactions = await _transactionDAO.getAllTransactions();
      final categories = await _categoryDAO.getAllCategories();
      final categoryMap = {for (var c in categories) c.id!: c.name};

      // Prepare CSV data
      List<List<dynamic>> csvData = [
        ['Date', 'Title', 'Category', 'Type', 'Amount'], // Header
      ];

      for (var transaction in transactions) {
        csvData.add([
          DateFormat('yyyy-MM-dd HH:mm').format(transaction.date),
          transaction.title,
          categoryMap[transaction.categoryId] ?? 'Unknown',
          transaction.type,
          transaction.amount.toStringAsFixed(2),
        ]);
      }

      // Convert to CSV string
      String csv = const ListToCsvConverter().convert(csvData);

      // Save to file
      final directory = await getExternalStorageDirectory();
      final fileName = 'expense_tracker_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.csv';
      final file = File('${directory!.path}/$fileName');
      await file.writeAsString(csv);

      // Open the file
      await OpenFile.open(file.path);

      return 'CSV exported successfully: $fileName';
    } catch (e) {
      return 'Failed to export CSV: $e';
    }
  }

  Future<String> exportToPDF() async {
    try {
      // Get all transactions and categories
      final transactions = await _transactionDAO.getAllTransactions();
      final categories = await _categoryDAO.getAllCategories();
      final categoryMap = {for (var c in categories) c.id!: c.name};

      // Create PDF document
      final pdf = pw.Document();

      // Calculate totals
      double totalIncome = 0;
      double totalExpense = 0;
      for (var transaction in transactions) {
        if (transaction.type.toLowerCase() == 'income') {
          totalIncome += transaction.amount;
        } else {
          totalExpense += transaction.amount;
        }
      }

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return [
              // Header
              pw.Header(
                level: 0,
                child: pw.Text(
                  'Expense Tracker Report',
                  style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
                ),
              ),
              pw.SizedBox(height: 20),

              // Summary
              pw.Text(
                'Summary',
                style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 10),
              pw.Table.fromTextArray(
                headers: ['Metric', 'Amount'],
                data: [
                  ['Total Income', 'Rs.${totalIncome.toStringAsFixed(2)}'],
                  ['Total Expenses', 'Rs.${totalExpense.toStringAsFixed(2)}'],
                  ['Net Balance', 'Rs.${(totalIncome - totalExpense).toStringAsFixed(2)}'],
                  ['Total Transactions', transactions.length.toString()],
                ],
              ),
              pw.SizedBox(height: 20),

              // Transactions table
              pw.Text(
                'Transaction Details',
                style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 10),
              pw.Table.fromTextArray(
                headers: ['Date', 'Title', 'Category', 'Type', 'Amount'],
                data: transactions.map((transaction) => [
                  DateFormat('yyyy-MM-dd HH:mm').format(transaction.date),
                  transaction.title,
                  categoryMap[transaction.categoryId] ?? 'Unknown',
                  transaction.type,
                  'Rs.${transaction.amount.toStringAsFixed(2)}',
                ]).toList(),
              ),

              // Footer
              pw.SizedBox(height: 20),
              pw.Text(
                'Generated on ${DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now())}',
                style: pw.TextStyle(fontSize: 10, fontStyle: pw.FontStyle.italic),
              ),
            ];
          },
        ),
      );

      // Save to file
      final directory = await getExternalStorageDirectory();
      final fileName = 'expense_tracker_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf';
      final file = File('${directory!.path}/$fileName');
      await file.writeAsBytes(await pdf.save());

      // Open the file
      await OpenFile.open(file.path);

      return 'PDF exported successfully: $fileName';
    } catch (e) {
      return 'Failed to export PDF: $e';
    }
  }
}