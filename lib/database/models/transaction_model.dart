class TransactionModel {
  int? id;
  String title;
  int? categoryId;
  double amount;
  DateTime date; // Use DateTime here for easier date handling in Dart
  String type; // income / expense

  TransactionModel({
    this.id,
    required this.title,
    this.categoryId,
    required this.amount,
    required this.date,
    required this.type,
  });

  // Convert from DB Map to Dart object
  factory TransactionModel.fromMap(Map<String, dynamic> json) =>
      TransactionModel(
        id: json['id'],
        title: json['title'],
        categoryId: json['category_id'],
        amount: json['amount'],
        date: DateTime.parse(json['date']), // parse string to DateTime
        type: json['type'],
      );

  // Convert Dart object to DB Map
  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'category_id': categoryId,
    'amount': amount,
    'date': date.toIso8601String(), // store date as ISO string in DB
    'type': type,
  };
}
