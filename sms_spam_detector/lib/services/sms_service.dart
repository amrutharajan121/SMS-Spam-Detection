// SMS Service temporarily disabled due to telephony package AGP compatibility issues
// To enable: Fix telephony package namespace or use alternative SMS package

/*
import 'package:telephony/telephony.dart';
import 'package:sms_spam_detector/services/onnx_inference_service.dart';
import 'package:flutter/widgets.dart';

// Top-level entry point for background SMS handling
@pragma('vm:entry-point')
backgroundMessageHandler(SmsMessage message) async {
  debugPrint("Background SMS: ${message.body}");
}

class SmsService {
  final Telephony _telephony = Telephony.instance;
  final OnnxInferenceService _inferenceService;

  SmsService(this._inferenceService);

  void init() {
    _telephony.listenIncomingSms(
      onNewMessage: (SmsMessage message) {
        _handleMessage(message);
      },
      onBackgroundMessage: backgroundMessageHandler,
    );
  }

  Future<void> _handleMessage(SmsMessage message) async {
    String? body = message.body;
    String? sender = message.address;
    
    if (body == null) return;
    
    print("New SMS from $sender: $body");
    final result = await _inferenceService.classify(body);
    print("Classification: ${result.isSpam ? "SPAM" : "HAM"} (Score: ${result.score})");
  }
}
*/
