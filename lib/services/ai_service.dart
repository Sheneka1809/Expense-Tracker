import 'package:expense_tracker/services/ml_service.dart';
import 'package:expense_tracker/database/category_dao.dart';
import 'package:expense_tracker/database/models/category_model.dart';

class AIService {
  final MLService ml = MLService();
  final CategoryDAO _categoryDAO = CategoryDAO();

  // Cache for categories to avoid repeated DB calls
  List<CategoryModel> _categories = [];

  // Keyword fallback mapping - aligned with new categorization logic
  static final Map<String, String> merchantCategoryMap = {
    // Food & Dining
    "swiggy": "Food",
    "zomato": "Food",
    "dominos": "Food",
    "pizza": "Food",
    "restaurant": "Food",
    "cafe": "Food",

    // Shopping
    "amazon": "Shopping",
    "flipkart": "Shopping",
    "myntra": "Shopping",
    "ajio": "Shopping",
    "bigbasket": "Shopping",
    "blinkit": "Shopping",

    // Travel & Transport
    "ola": "Travel",
    "uber": "Travel",
    "makemytrip": "Travel",
    "irctc": "Travel",
    "redbus": "Travel",
    "abhibus": "Travel",

    // Bills & Utilities
    "electricity": "Bills",
    "water": "Bills",
    "gas": "Bills",
    "broadband": "Bills",
    "phone": "Bills",
    "mobile": "Bills",

    // Entertainment
    "netflix": "Entertainment",
    "prime": "Entertainment",
    "hotstar": "Entertainment",
    "zee5": "Entertainment",
    "bookmyshow": "Entertainment",

    // General/Miscellaneous
    "phonepe": "General",
    "google pay": "General",
    "gpay": "General",
    "paytm": "General",
    "bhima": "General",
  };

  AIService() {
    // Load ML model on startup
    ml.loadModel();
    _loadCategories(); // Load categories for prediction
  }

  Future<void> _loadCategories() async {
    _categories = await _categoryDAO.getAllCategories();
  }

  /// First tries ML model prediction, falls back to keyword match
  Future<String> predictCategoryForText(String text) async {
    // Ensure categories are loaded
    if (_categories.isEmpty) {
      await _loadCategories();
    }

    // Try ML prediction
    final pred = ml.predict(text);
    if (pred != 'Others' && _isValidCategory(pred)) return pred;

    // Fallback to keyword mapping
    return detectCategory(text);
  }

  /// Check if predicted category exists in database
  bool _isValidCategory(String categoryName) {
    return _categories.any((cat) => cat.name == categoryName);
  }

  /// User corrected category → train ML model
  Future<void> userCorrectedCategory(String text, String correctLabel) async {
    await ml.partialTrain(text, correctLabel);
    // Refresh categories in case new ones were added
    await _loadCategories();
  }

  /// When new category is added, refresh the category list
  Future<void> categoryAdded() async {
    await _loadCategories();
  }

  /// Fallback keyword-based detection
  String detectCategory(String merchantName) {
    merchantName = merchantName.toLowerCase();
    for (var keyword in merchantCategoryMap.keys) {
      if (merchantName.contains(keyword)) {
        return merchantCategoryMap[keyword]!;
      }
    }
    return "Others";
  }
}
