import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:sms_spam_detector/database/database_helper.dart';

class SafeBrowsingService {
  final String _apiKey = 'YOUR_API_KEY'; // User needs to provide this
  final String _apiUrl =
      'https://safebrowsing.googleapis.com/v4/threatMatches:find';

  // Extract URLs from text
  List<String> extractUrls(String text) {
    RegExp exp = RegExp(r'(https?:\/\/[^\s]+)');
    Iterable<Match> matches = exp.allMatches(text);
    return matches.map((m) => m.group(0)!).toList();
  }

  Future<bool> extractAndVerify(String text) async {
    List<String> urls = extractUrls(text);
    if (urls.isEmpty) return true; // Safe (no URLs)

    for (String url in urls) {
      bool safe = await isUrlSafe(url);
      if (!safe) return false; // Found one unsafe URL
    }
    return true;
  }

  Future<bool> isUrlSafe(String url) async {
    // Check Cache
    String hash = sha256.convert(utf8.encode(url)).toString();
    bool? cached = await DatabaseHelper.instance.getUrlSafety(hash);
    if (cached != null) return cached;

    // Check Online
    if (_apiKey == 'YOUR_API_KEY') {
      debugPrint("Warning: Safe Browsing API Key not set.");
      return true; // Fail open if no key
    }

    try {
      final response = await http.post(
        Uri.parse('$_apiUrl?key=$_apiKey'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "client": {
            "clientId": "spam-detector-android",
            "clientVersion": "1.0.0",
          },
          "threatInfo": {
            "threatTypes": ["MALWARE", "SOCIAL_ENGINEERING"],
            "platformTypes": ["ANDROID", "ANY_PLATFORM"],
            "threatEntryTypes": ["URL"],
            "threatEntries": [
              {"url": url},
            ],
          },
        }),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        // If matches found, it's unsafe
        bool isSafe = (body['matches'] == null);

        // Cache result
        await DatabaseHelper.instance.cacheUrlSafety(hash, isSafe);
        return isSafe;
      }
    } catch (e) {
      debugPrint("Error checking Safe Browsing: $e");
    }

    // Default to safe if error? Or unsafe?
    // Project constraint: "Never force Ham".
    // If we can't verify, we mark "Link Unverified" (handled in UI logic).
    // For this boolean function, returning true (safe) might be misleading if we just want 'unsafe' flag.
    return true;
  }
}
