import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:onnxruntime/onnxruntime.dart';
import 'package:sms_spam_detector/services/text_preprocessor.dart';
import 'package:sms_spam_detector/services/tfidf_vectorizer.dart';

// --- Message Classes for Isolate Communication ---
class InferenceRequest {
  final String text;
  InferenceRequest(this.text);
}

class InferenceResponse {
  final double score;
  final bool isSpam;
  final Map<String, double> individualScores;
  InferenceResponse(this.score, this.isSpam, this.individualScores);
}

class _InitData {
  final String assetsJson;
  final Uint8List bilstmBytes;
  final Uint8List cnnBytes;
  final Uint8List cnnLstmBytes;
  final Uint8List lrBytes;

  _InitData({
    required this.assetsJson,
    required this.bilstmBytes,
    required this.cnnBytes,
    required this.cnnLstmBytes,
    required this.lrBytes,
  });
}

// --- Inference Service ---
class OnnxInferenceService {
  Isolate? _isolate;
  SendPort? _sendPort;
  final _responseController = StreamController<InferenceResponse>.broadcast();
  final _initCompleter = Completer<void>();

  Future<void> waitToBeReady() => _initCompleter.future;

  Future<void> initialize() async {
    debugPrint("📦 [ONNX] Loading assets JSON...");
    String assetsJson = await rootBundle.loadString('assets/model_assets.json');
    debugPrint("✅ [ONNX] Assets JSON loaded: ${assetsJson.length} bytes");

    // Load model bytes
    debugPrint("📦 [ONNX] Loading BiLSTM model...");
    final bilstmBytes = await _loadBytes('assets/models/bilstm_quant.onnx');
    debugPrint("✅ [ONNX] BiLSTM loaded: ${bilstmBytes.length} bytes");

    debugPrint("📦 [ONNX] Loading CNN model...");
    final cnnBytes = await _loadBytes('assets/models/cnn_quant.onnx');
    debugPrint("✅ [ONNX] CNN loaded: ${cnnBytes.length} bytes");

    debugPrint("📦 [ONNX] Loading CNN-LSTM model...");
    final cnnLstmBytes = await _loadBytes('assets/models/cnn_lstm_quant.onnx');
    debugPrint("✅ [ONNX] CNN-LSTM loaded: ${cnnLstmBytes.length} bytes");

    debugPrint("📦 [ONNX] Loading LR model...");
    final lrBytes = await _loadBytes('assets/models/lr_quant.onnx');
    debugPrint("✅ [ONNX] LR loaded: ${lrBytes.length} bytes");

    // Spawn Isolate
    debugPrint("🔄 [ONNX] Spawning inference isolate...");
    final receivePort = ReceivePort();
    _isolate = await Isolate.spawn(
      _inferenceIsolateEntry,
      receivePort.sendPort,
    );
    debugPrint("✅ [ONNX] Isolate spawned");

    // Handshake
    debugPrint("🤝 [ONNX] Waiting for isolate handshake...");
    final broadcastPort = receivePort.asBroadcastStream();
    _sendPort = await broadcastPort.first as SendPort;
    debugPrint("✅ [ONNX] Handshake complete");

    // Send Init Data
    debugPrint("📤 [ONNX] Sending init data to isolate...");
    _sendPort!.send(
      _InitData(
        assetsJson: assetsJson,
        bilstmBytes: bilstmBytes,
        cnnBytes: cnnBytes,
        cnnLstmBytes: cnnLstmBytes,
        lrBytes: lrBytes,
      ),
    );
    debugPrint("✅ [ONNX] Init data sent");

    // Listen for results
    final initCompleter = Completer<void>();

    final subscription = broadcastPort.listen((message) {
      if (message is InferenceResponse) {
        _responseController.add(message);
      } else if (message is String) {
        if (message == "INIT_SUCCESS") {
          if (!_initCompleter.isCompleted) _initCompleter.complete();
        } else if (message.startsWith("INIT_ERROR")) {
          if (!_initCompleter.isCompleted) {
            _initCompleter.completeError(Exception(message));
          }
        }
      }
    });

    debugPrint("🎉 [ONNX] Initialization complete!");

    try {
      await initCompleter.future;
      debugPrint("✅ [ONNX] Isolate confirmed initialization success");
    } catch (e) {
      debugPrint("❌ [ONNX] Isolate initialization failed: $e");
      subscription.cancel(); // cleanup
      rethrow;
    }
  }

  Future<Uint8List> _loadBytes(String path) async {
    final data = await rootBundle.load(path);
    return data.buffer.asUint8List();
  }

  Future<InferenceResponse> classify(String text) async {
    await waitToBeReady();
    debugPrint("📨 [ONNX] Sending classification request...");
    _sendPort!.send(InferenceRequest(text));
    debugPrint("⏳ [ONNX] Waiting for response...");
    final response = await _responseController.stream.first;
    debugPrint("✅ [ONNX] Got response: score=${response.score}");
    return response;
  }

  void dispose() {
    _isolate?.kill();
    _responseController.close();
  }
}

// --- Isolate Entry Point ---
void _inferenceIsolateEntry(SendPort sendPort) {
  OrtEnv.instance.init();
  final receivePort = ReceivePort();
  sendPort.send(receivePort.sendPort);

  OrtSession? sessionBiLSTM;
  OrtSession? sessionCNN;
  OrtSession? sessionCNNLSTM;
  OrtSession? sessionLR;

  TextPreprocessor? tokenizer;
  TfidfVectorizer? vectorizer;

  receivePort.listen((message) async {
    if (message is _InitData) {
      try {
        // Initialize Models
        final sessionOptions = OrtSessionOptions();

        sessionBiLSTM = OrtSession.fromBuffer(
          message.bilstmBytes,
          sessionOptions,
        );
        sessionCNN = OrtSession.fromBuffer(message.cnnBytes, sessionOptions);
        sessionCNNLSTM = OrtSession.fromBuffer(
          message.cnnLstmBytes,
          sessionOptions,
        );
        sessionLR = OrtSession.fromBuffer(message.lrBytes, sessionOptions);

        // Initialize Preprocessors
        final assets = jsonDecode(message.assetsJson);
        tokenizer = TextPreprocessor(assets);
        vectorizer = TfidfVectorizer(assets);

        sessionOptions.release();
        sendPort.send("INIT_SUCCESS");
      } catch (e, stack) {
        debugPrint("Model initialization error: $e");
        sendPort.send("INIT_ERROR: $e\n$stack");
      }
    } else if (message is InferenceRequest) {
      if (sessionBiLSTM == null || tokenizer == null || vectorizer == null) {
        sendPort.send(InferenceResponse(0.0, false, {}));
        return;
      }

      try {
        // Preprocess text
        List<int> sequence = tokenizer!.textsToSequences(message.text);
        List<int> padded = tokenizer!.padSequence(sequence, 100);
        List<double> tfidfVector = vectorizer!.transform(message.text);

        double tfidfSum = tfidfVector.fold(0, (a, b) => a + b);
        debugPrint(
          "📝 [ONNX] Preprocessing: SeqLen=${sequence.length}, PaddedLen=${padded.length}, TF-IDF Sum=${tfidfSum.toStringAsFixed(4)}",
        );
        if (sequence.isEmpty) {
          debugPrint(
            "⚠️ [ONNX] Warning: Sequence is empty for text: '${message.text}'",
          );
        }

        // Run inference on each model
        double scoreBiLSTM = _runModel(sessionBiLSTM!, padded);
        double scoreCNN = _runModel(sessionCNN!, padded);
        double scoreCNNLSTM = _runModel(sessionCNNLSTM!, padded);
        double scoreLR = _runModelTfidf(sessionLR!, tfidfVector);

        // Ensemble
        // Ensemble
        Map<String, dynamic> weights = tokenizer!.ensembleWeights ?? {};
        double wBiLSTM = (weights['bilstm'] as num?)?.toDouble() ?? 0.25;
        double wCNN = (weights['cnn'] as num?)?.toDouble() ?? 0.25;
        double wCNNLSTM = (weights['cnn_lstm'] as num?)?.toDouble() ?? 0.25;
        double wLR = (weights['lr'] as num?)?.toDouble() ?? 0.25;
        double threshold = (weights['threshold'] as num?)?.toDouble() ?? 0.5;

        debugPrint(
          "⚖️ [ONNX] Weights: BiLSTM=$wBiLSTM, CNN=$wCNN, CNN-LSTM=$wCNNLSTM, LR=$wLR",
        );
        debugPrint(
          "📊 [ONNX] Individual Scores: BiLSTM=$scoreBiLSTM, CNN=$scoreCNN, CNN-LSTM=$scoreCNNLSTM, LR=$scoreLR",
        );

        double finalScore =
            ((wBiLSTM * scoreBiLSTM) +
                    (wCNN * scoreCNN) +
                    (wCNNLSTM * scoreCNNLSTM) +
                    (wLR * scoreLR))
                .clamp(0.0, 1.0);

        debugPrint(
          "🧮 [ONNX] Weighted Contributions: BiLSTM=${(wBiLSTM * scoreBiLSTM).toStringAsFixed(4)}, CNN=${(wCNN * scoreCNN).toStringAsFixed(4)}, CNN-LSTM=${(wCNNLSTM * scoreCNNLSTM).toStringAsFixed(4)}, LR=${(wLR * scoreLR).toStringAsFixed(4)}",
        );

        debugPrint(
          "🎯 [ONNX] Final Ensembled Score: $finalScore (Threshold: $threshold)",
        );

        bool isSpam = finalScore >= threshold;

        sendPort.send(
          InferenceResponse(finalScore, isSpam, {
            'BiLSTM': scoreBiLSTM,
            'CNN': scoreCNN,
            'CNN-LSTM': scoreCNNLSTM,
            'LR': scoreLR,
          }),
        );
      } catch (e) {
        debugPrint("Inference Error: $e");
        sendPort.send(InferenceResponse(0.0, false, {}));
      }
    }
  });
}

// Helper function for sequence models
double _runModel(OrtSession session, List<int> paddedSequence) {
  try {
    final runOptions = OrtRunOptions();

    // Create input tensor - Int64 with shape [1, 100]
    // Create input tensor - Float32 with shape [1, 100]
    final shape = [1, paddedSequence.length];
    final floatData = Float32List.fromList(
      paddedSequence.map((e) => e.toDouble()).toList(),
    );
    final inputTensor = OrtValueTensor.createTensorWithDataList(
      floatData,
      shape,
    );

    // Run inference
    final inputs = {session.inputNames.first: inputTensor};
    final outputs = session.run(runOptions, inputs);

    // Extract output - assuming single output with shape [1, 1]
    final outputValue = outputs[0]?.value;
    double score = 0.0;

    if (outputValue is List) {
      score = (outputValue[0] is List)
          ? (outputValue[0][0] as num).toDouble()
          : (outputValue[0] as num).toDouble();
    }

    // Cleanup
    inputTensor.release();
    for (var output in outputs) {
      output?.release();
    }
    runOptions.release();

    return score;
  } catch (e, stack) {
    debugPrint("❌ Model run error ($session): $e");
    debugPrint(stack.toString());
    return 0.0;
  }
}

// Helper function for TF-IDF model (Logistic Regression)
double _runModelTfidf(OrtSession session, List<double> tfidfVector) {
  try {
    final runOptions = OrtRunOptions();

    // Create input tensor - Float32 with shape [1, vocab_size]
    final shape = [1, tfidfVector.length];
    final floatData = Float32List.fromList(tfidfVector);
    final inputTensor = OrtValueTensor.createTensorWithDataList(
      floatData,
      shape,
    );

    // Run inference
    final inputs = {session.inputNames.first: inputTensor};
    final outputs = session.run(runOptions, inputs);

    // LR model usually has two outputs:
    // output[0]: class label (int64)
    // output[1]: probabilities (seq(map(int64, tensor(float))))
    double score = 0.0;

    if (outputs.length > 1) {
      // Extract from the ZipMap in output[1]
      final probValue = outputs[1]?.value;
      if (probValue is List && probValue.isNotEmpty) {
        try {
          final firstElement = probValue[0];
          if (firstElement is Map) {
            // Label 1 is typically spam
            final prob = firstElement[1] ?? firstElement["1"];
            if (prob != null) {
              score = (prob as num).toDouble();
            }
          }
        } catch (e) {
          debugPrint("⚠️ [ONNX] Error parsing probability ZipMap: $e");
        }
      }
    } else if (outputs.isNotEmpty) {
      // Fallback to output[0] if only one output
      final labelValue = outputs[0]?.value;
      if (labelValue is List && labelValue.isNotEmpty) {
        score = (labelValue[0] as num).toDouble();
      }
    }

    // Cleanup
    inputTensor.release();
    for (var output in outputs) {
      output?.release();
    }
    runOptions.release();

    return score;
  } catch (e, stack) {
    debugPrint("❌ TF-IDF model run error: $e");
    debugPrint(stack.toString());
    return 0.0;
  }
}
