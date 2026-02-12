class TextPreprocessor {
  Map<String, int> wordIndex = {};
  String? oovToken;
  int? numWords;
  Map<String, dynamic>? ensembleWeights;

  TextPreprocessor(Map<String, dynamic> assets) {
    wordIndex = Map<String, int>.from(
      assets['word_index'].map((k, v) => MapEntry(k, (v as num).toInt())),
    );
    oovToken = assets['oov_token'];
    numWords = assets['num_words'];
    ensembleWeights = assets['ensemble_weights'];
  }

  static Future<TextPreprocessor> fromAsset(Map<String, dynamic> json) async {
    return TextPreprocessor(json);
  }

  List<String> _tokenize(String text) {
    // Keras Tokenizer logic:
    // 1. Lowercase
    String lower = text.toLowerCase();
    // 2. Filter characters (default filters: !"#$%&()*+,-./:;<=>?@[\]^_`{|}~\t\n)
    // We'll use a regex to replace them with whitespace
    String clean = lower.replaceAll(
      RegExp(r'[!"#$%&()*+,-./:;<=>?@[\]^_`{|}~\t\n]'),
      ' ',
    );
    // 3. Split by whitespace
    return clean.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
  }

  List<int> textsToSequences(String text) {
    List<String> tokens = _tokenize(text);
    List<int> sequence = [];

    for (String token in tokens) {
      int? index = wordIndex[token];

      // Handle OOV
      if (index == null && oovToken != null) {
        index = wordIndex[oovToken];
      }

      if (index != null) {
        if (numWords == null || index < numWords!) {
          sequence.add(index);
        }
      }
    }
    return sequence;
  }

  List<int> padSequence(List<int> sequence, int maxLen) {
    if (sequence.length >= maxLen) {
      // Truncate (pre usually means take last maxLen, post means take first.
      // Default pad_sequences is pre-padding and pre-truncating?)
      // Actually standard Keras default is 'pre' for both.
      // But commonly for determining latest context in RNN, we keep the end.
      return sequence.sublist(sequence.length - maxLen);
    } else {
      // Pad (pre)
      List<int> padded = List.filled(maxLen - sequence.length, 0) + sequence;
      return padded;
    }
  }
}
