import 'package:flutter/foundation.dart';
import 'package:flutter_sms_inbox/flutter_sms_inbox.dart';
import 'package:sms_spam_detector/services/database_service.dart';
import 'package:sms_spam_detector/services/onnx_inference_service.dart';

class SmsSyncService {
  final OnnxInferenceService _inferenceService;
  final DatabaseService _dbService = DatabaseService();
  final SmsQuery _query = SmsQuery();

  SmsSyncService(this._inferenceService);

  Future<void> syncMessages() async {
    try {
      debugPrint("🔄 SmsSyncService: Fetching SMS messages...");
      final messages = await _query.querySms(
        kinds: [SmsQueryKind.inbox],
        // count: 200,
      );
      debugPrint("✅ SmsSyncService: Fetched ${messages.length} messages.");

      int newCount = 0;
      List<Map<String, dynamic>> messagesToProcess = [];

      // 1. Filter and Store (Store First)
      for (final message in messages) {
        final body = message.body;
        final sender = message.address;
        final date = message.date;
        final messageId = message.id.toString();

        if (body == null) continue;

        // Check if exists
        final exists = await _dbService.messageExists(messageId);
        if (exists) {
          continue;
        }

        debugPrint("💾 SmsSyncService: Storing raw message $messageId...");

        // Store with 'processing' status
        final msgMap = {
          'message_id': messageId,
          'sender_id': sender ?? 'Unknown',
          'score': -1.0, // Placeholder
          'status': 'processing', // Temporary status
          'body': body,
          'timestamp':
              date?.millisecondsSinceEpoch ??
              DateTime.now().millisecondsSinceEpoch,
          'is_hidden': 0,
        };

        await _dbService.insertMessage(msgMap);
        messagesToProcess.add(msgMap);
        newCount++;
      }

      if (messagesToProcess.isEmpty) {
        debugPrint("✅ SmsSyncService: No new messages to process.");
        return;
      }

      debugPrint(
        "🔄 SmsSyncService: Processing ${messagesToProcess.length} stored messages...",
      );

      // 2. Process and Update (Process Later)
      for (final msg in messagesToProcess) {
        final body = msg['body'] as String;
        final messageId = msg['message_id'] as String;

        try {
          debugPrint("🔍 Processing message $messageId...");

          final sender = msg['sender_id'] as String;
          final isTagged = await _dbService.isSenderTagged(sender);

          if (isTagged) {
            debugPrint(
              "🛑 Sender $sender is tagged! Skipping AI, marking as SPAM.",
            );
            await _dbService.updateMessageScore(messageId, 1.0, 'spam');
            continue;
          }

          final result = await _inferenceService.classify(body);

          final status = result.isSpam ? 'spam' : 'inbox';
          debugPrint(
            "✅ Classified $messageId as $status (score: ${result.score})",
          );

          await _dbService.updateMessageScore(messageId, result.score, status);
        } catch (e) {
          debugPrint("❌ Error processing message $messageId: $e");
          // Optionally update status to 'error' or leave as 'processing' to retry later
        }
      }

      debugPrint(
        "✅ SmsSyncService: Sync complete. Processed $newCount new messages.",
      );
    } catch (e) {
      debugPrint("❌ SmsSyncService: Error syncing messages: $e");
    }
  }
}
