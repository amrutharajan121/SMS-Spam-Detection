import 'dart:math';
import 'package:flutter/foundation.dart';

class TfidfVectorizer {
  Map<String, int> vocabulary = {};
  List<double> idf = [];
  bool useIdf = true;
  bool smoothIdf = true;
  bool sublinearTf = false;
  String norm = 'l2';

  TfidfVectorizer(Map<String, dynamic> assets) {
    vocabulary = Map<String, int>.from(assets['tfidf_vocab']);
    var idfData = assets['tfidf_idf'];
    idf = (idfData != null)
        ? (idfData as List).map((e) => (e as num).toDouble()).toList()
        : [];

    var config = assets['tfidf_config'];
    if (config != null) {
      useIdf = config['use_idf'] ?? true;
      smoothIdf = config['smooth_idf'] ?? true;
      sublinearTf = config['sublinear_tf'] ?? false;
      norm = config['norm'] ?? 'l2';
    }

    // Safety check: if useIdf is true but idf list is empty, disable it to prevent crash
    if (useIdf && idf.isEmpty) {
      debugPrint(
        "⚠️ [TfidfVectorizer] Warning: use_idf is true but IDFs are missing. Disabling IDF.",
      );
      useIdf = false;
    }
  }

  List<double> transform(String text) {
    // 1. Tokenize (Simple splitting, aligning with sklearn's default token_pattern)
    // Sklearn default: r"(?u)\b\w\w+\b" (words of 2+ chars)
    RegExp tokenPattern = RegExp(r'\b\w\w+\b', caseSensitive: false);
    Iterable<Match> matches = tokenPattern.allMatches(text.toLowerCase());
    List<String> tokens = matches.map((m) => m.group(0)!).toList();

    // 2. Count term frequencies
    Map<int, int> termCounts = {};
    for (String token in tokens) {
      if (vocabulary.containsKey(token)) {
        int idx = vocabulary[token]!;
        termCounts[idx] = (termCounts[idx] ?? 0) + 1;
      }
    }

    // 3. To TF-IDF
    // Initialize sparse vector (dense representation for output)
    List<double> vector = List.filled(vocabulary.length, 0.0);

    termCounts.forEach((idx, count) {
      double tf = count.toDouble();
      if (sublinearTf) {
        tf = 1.0 + log(tf);
      }

      double val = tf;
      if (useIdf) {
        val *= idf[idx];
      }
      vector[idx] = val;
    });

    // 4. Normalize
    if (norm == 'l2') {
      double sumSq = 0.0;
      for (double v in vector) {
        sumSq += v * v;
      }
      if (sumSq > 0) {
        double scale = 1.0 / sqrt(sumSq);
        for (int i = 0; i < vector.length; i++) {
          vector[i] *= scale;
        }
      }
    } else if (norm == 'l1') {
      double sum = 0.0;
      for (double v in vector) {
        sum += v.abs();
      }
      if (sum > 0) {
        double scale = 1.0 / sum;
        for (int i = 0; i < vector.length; i++) {
          vector[i] *= scale;
        }
      }
    }

    return vector;
  }
}
