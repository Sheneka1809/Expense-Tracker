// lib/services/ml_service.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:path_provider/path_provider.dart';

class MLService {
  // MODEL STRUCTURE
  // vocab: word -> index
  Map<String, int> _vocab = {};
  // class -> number of docs
  Map<String, int> _classDocCount = {};
  // class -> total token count (sum of all token frequencies in that class)
  Map<String, int> _classTokenCount = {};
  // class -> Map<tokenIndex, count>
  Map<String, Map<int, int>> _tokenCounts = {};

  int _totalDocs = 0;
  final double _alpha = 1.0; // Laplace smoothing

  // ---- Persistence ----
  Future<File> get _modelFile async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/nb_model.json');
  }

  Future<void> saveModel() async {
    final file = await _modelFile;
    final data = {
      'vocab': _vocab,
      'classDocCount': _classDocCount,
      'classTokenCount': _classTokenCount,
      // convert tokenCounts inner map keys to string because json keys must be strings
      'tokenCounts': _tokenCounts.map((cls, inner) =>
          MapEntry(cls, inner.map((k, v) => MapEntry(k.toString(), v)))),
      'totalDocs': _totalDocs,
    };
    await file.writeAsString(jsonEncode(data));
  }

  Future<bool> loadModel() async {
    try {
      final file = await _modelFile;
      if (!await file.exists()) {
        // If no model exists, train with initial data
        await _initializeWithTrainingData();
        return true;
      }
      final raw = await file.readAsString();
      final Map<String, dynamic> data = jsonDecode(raw);

      _vocab = Map<String, int>.from(data['vocab'] ?? {});
      _classDocCount = Map<String, int>.from(data['classDocCount'] ?? {});
      _classTokenCount =
          Map<String, int>.from(data['classTokenCount'] ?? {});

      final Map<String, dynamic> rawTokenCounts =
          Map<String, dynamic>.from(data['tokenCounts'] ?? {});
      _tokenCounts.clear();
      rawTokenCounts.forEach((cls, innerMap) {
        final Map<String, dynamic> inner = Map<String, dynamic>.from(innerMap);
        _tokenCounts[cls] =
            inner.map((k, v) => MapEntry(int.parse(k), v as int));
      });

      _totalDocs = data['totalDocs'] ?? 0;
      return true;
    } catch (e) {
      // If loading fails, try to initialize with training data
      await _initializeWithTrainingData();
      return true;
    }
  }

  // ---- Tokenizer & vectorization ----
  List<String> _tokenize(String text) {
    text = text.toLowerCase();
    final regex = RegExp(r'\w+');
    final matches = regex.allMatches(text);
    return matches.map((m) => m.group(0)!).toList();
  }

  List<int> _textToIndices(String text, {bool addToVocab = false}) {
    final tokens = _tokenize(text);
    final List<int> indices = [];
    for (final t in tokens) {
      if (_vocab.containsKey(t)) {
        indices.add(_vocab[t]!);
      } else if (addToVocab) {
        final idx = _vocab.length;
        _vocab[t] = idx;
        indices.add(idx);
      }
    }
    return indices;
  }

  // ---- Training ----
  /// Train on a single labeled example (incremental)
  Future<void> partialTrain(String text, String label,
      {bool addToVocab = true}) async {
    final indices = _textToIndices(text, addToVocab: addToVocab);

    if (!_classDocCount.containsKey(label)) {
      _classDocCount[label] = 0;
      _classTokenCount[label] = 0;
      _tokenCounts[label] = {};
    }

    _classDocCount[label] = _classDocCount[label]! + 1;
    _totalDocs += 1;

    for (final idx in indices) {
      _tokenCounts[label]![idx] = (_tokenCounts[label]![idx] ?? 0) + 1;
      _classTokenCount[label] = _classTokenCount[label]! + 1;
    }
    await saveModel();
  }

  /// Train from a labeled dataset (list of pairs)
  Future<void> trainFromLabeled(List<Map<String, String>> examples) async {
    // examples: [{ 'text': 'swiggy order ...', 'label': 'Food' }, ...]
    // Rebuild model from scratch
    _vocab.clear();
    _classDocCount.clear();
    _classTokenCount.clear();
    _tokenCounts.clear();
    _totalDocs = 0;

    // First pass: build vocab (ensures deterministic indices)
    for (final ex in examples) {
      final tokens = _tokenize(ex['text']!);
      for (final t in tokens) {
        if (!_vocab.containsKey(t)) {
          _vocab[t] = _vocab.length;
        }
      }
    }

    // Second pass: count
    for (final ex in examples) {
      final text = ex['text']!;
      final label = ex['label']!;
      final indices = _textToIndices(text, addToVocab: false);

      _classDocCount[label] = (_classDocCount[label] ?? 0) + 1;
      _totalDocs += 1;
      _classTokenCount[label] = (_classTokenCount[label] ?? 0);

      _tokenCounts.putIfAbsent(label, () => {});
      for (final idx in indices) {
        _tokenCounts[label]![idx] = (_tokenCounts[label]![idx] ?? 0) + 1;
        _classTokenCount[label] = _classTokenCount[label]! + 1;
      }
    }

    await saveModel();
  }

  // ---- Prediction ----
  /// returns Map<label, probability> (normalized)
  Map<String, double> predictProba(String text) {
    if (_totalDocs == 0 || _vocab.isEmpty) {
      return {};
    }

    final indices = _textToIndices(text, addToVocab: false);
    final vocabSize = max(1, _vocab.length);
    final Map<String, double> logScores = {};

    for (final cls in _classDocCount.keys) {
      final prior = (_classDocCount[cls]! + 0.0) / _totalDocs;
      double logScore = (prior > 0) ? log(prior) : double.negativeInfinity;

      final classTokenTotal = (_classTokenCount[cls] ?? 0);

      // token frequencies in input
      final Map<int, int> tokenFreq = {};
      for (final idx in indices) tokenFreq[idx] = (tokenFreq[idx] ?? 0) + 1;

      for (final entry in tokenFreq.entries) {
        final idx = entry.key;
        final count = entry.value;
        final tokenCountInClass = (_tokenCounts[cls]?[idx] ?? 0);

        final prob =
            (tokenCountInClass + _alpha) / (classTokenTotal + _alpha * vocabSize);
        // protect against prob == 0
        logScore += count * (prob > 0 ? log(prob) : double.negativeInfinity);
      }
      logScores[cls] = logScore;
    }

    // convert log-scores to probabilities using stable log-sum-exp
    final double lse = _logSumExp(logScores.values.toList());
    final Map<String, double> probs = {};
    logScores.forEach((k, v) {
      probs[k] = (v.isFinite) ? exp(v - lse) : 0.0;
    });

    return probs;
  }

  /// Predict top label (argmax). Returns 'Others' if model empty.
  String predict(String text) {
    final probs = predictProba(text);
    if (probs.isEmpty) return 'Others';
    String best = probs.keys.first;
    double bestP = probs[best]!;
    probs.forEach((k, v) {
      if (v > bestP) {
        best = k;
        bestP = v;
      }
    });
    return best;
  }

  // ---- Initial Training Data ----
  Future<void> _initializeWithTrainingData() async {
    final trainingData = [
      // Food & Dining
      {'text': 'swiggy order', 'label': 'Food'},
      {'text': 'zomato delivery', 'label': 'Food'},
      {'text': 'dominos pizza', 'label': 'Food'},
      {'text': 'kfc chicken', 'label': 'Food'},
      {'text': 'mcdonalds burger', 'label': 'Food'},
      {'text': 'starbucks coffee', 'label': 'Food'},
      {'text': 'subway sandwich', 'label': 'Food'},
      {'text': 'pizzahut pizza', 'label': 'Food'},
      {'text': 'cafe coffee day', 'label': 'Food'},
      {'text': 'restaurant bill', 'label': 'Food'},

      // Shopping
      {'text': 'amazon purchase', 'label': 'Shopping'},
      {'text': 'flipkart order', 'label': 'Shopping'},
      {'text': 'myntra shopping', 'label': 'Shopping'},
      {'text': 'ajio fashion', 'label': 'Shopping'},
      {'text': 'bigbasket grocery', 'label': 'Shopping'},
      {'text': 'blinkit delivery', 'label': 'Shopping'},
      {'text': 'dmart supermarket', 'label': 'Shopping'},
      {'text': 'reliance trends', 'label': 'Shopping'},
      {'text': 'lifestyle store', 'label': 'Shopping'},
      {'text': 'shoppers stop', 'label': 'Shopping'},

      // Travel & Transport
      {'text': 'ola cab', 'label': 'Travel'},
      {'text': 'uber ride', 'label': 'Travel'},
      {'text': 'makemytrip booking', 'label': 'Travel'},
      {'text': 'irctc train', 'label': 'Travel'},
      {'text': 'redbus ticket', 'label': 'Travel'},
      {'text': 'abhibus bus', 'label': 'Travel'},
      {'text': 'indigo airlines', 'label': 'Travel'},
      {'text': 'spicejet flight', 'label': 'Travel'},
      {'text': 'metro rail', 'label': 'Travel'},
      {'text': 'auto rickshaw', 'label': 'Travel'},

      // Bills & Utilities
      {'text': 'electricity bill', 'label': 'Bills'},
      {'text': 'water bill', 'label': 'Bills'},
      {'text': 'gas bill', 'label': 'Bills'},
      {'text': 'broadband bill', 'label': 'Bills'},
      {'text': 'phone bill', 'label': 'Bills'},
      {'text': 'mobile bill', 'label': 'Bills'},
      {'text': 'internet bill', 'label': 'Bills'},
      {'text': 'cable tv bill', 'label': 'Bills'},
      {'text': 'landline bill', 'label': 'Bills'},
      {'text': 'electric bill', 'label': 'Bills'},

      // Entertainment
      {'text': 'netflix subscription', 'label': 'Entertainment'},
      {'text': 'prime video', 'label': 'Entertainment'},
      {'text': 'hotstar premium', 'label': 'Entertainment'},
      {'text': 'zee5 subscription', 'label': 'Entertainment'},
      {'text': 'altbalaji premium', 'label': 'Entertainment'},
      {'text': 'bookmyshow ticket', 'label': 'Entertainment'},
      {'text': 'pvr cinemas', 'label': 'Entertainment'},
      {'text': 'inox movies', 'label': 'Entertainment'},
      {'text': 'spotify music', 'label': 'Entertainment'},
      {'text': 'gaana plus', 'label': 'Entertainment'},

      // General/Miscellaneous
      {'text': 'phonepe transfer', 'label': 'General'},
      {'text': 'google pay', 'label': 'General'},
      {'text': 'gpay transaction', 'label': 'General'},
      {'text': 'paytm payment', 'label': 'General'},
      {'text': 'bhima app', 'label': 'General'},
      {'text': 'cred cashback', 'label': 'General'},
      {'text': 'simpl payment', 'label': 'General'},
      {'text': 'lazypay emi', 'label': 'General'},
      {'text': 'freecharge recharge', 'label': 'General'},
      {'text': 'mobikwik wallet', 'label': 'General'},

      // Income
      {'text': 'salary credit', 'label': 'Income'},
      {'text': 'salary deposited', 'label': 'Income'},
      {'text': 'freelance payment', 'label': 'Income'},
      {'text': 'refund credited', 'label': 'Income'},
      {'text': 'cashback received', 'label': 'Income'},
      {'text': 'interest credited', 'label': 'Income'},
      {'text': 'dividend received', 'label': 'Income'},
      {'text': 'bonus credited', 'label': 'Income'},
      {'text': 'commission received', 'label': 'Income'},
      {'text': 'prize money', 'label': 'Income'},
    ];

    await trainFromLabeled(trainingData);
  }

  // ---- Helpers ----
  double _logSumExp(List<double> arr) {
    if (arr.isEmpty) return double.negativeInfinity;
    double m = arr.reduce((a, b) => a > b ? a : b);
    if (!m.isFinite) return double.negativeInfinity;
    double sum = 0.0;
    for (final v in arr) {
      sum += exp(v - m);
    }
    return m + log(sum);
  }

  /// Optionally: helper to return confidence (highest class probability)
  double predictConfidence(String text) {
    final probs = predictProba(text);
    if (probs.isEmpty) return 0.0;
    final best = probs.values.reduce((a, b) => a > b ? a : b);
    return best;
  }

  // Clear model (for debugging / reset)
  Future<void> clearModel() async {
    _vocab.clear();
    _classDocCount.clear();
    _classTokenCount.clear();
    _tokenCounts.clear();
    _totalDocs = 0;
    await saveModel();
  }
}
