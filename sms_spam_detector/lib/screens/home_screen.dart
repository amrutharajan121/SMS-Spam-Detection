import 'dart:async';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sms_spam_detector/services/onnx_inference_service.dart';
import 'package:sms_spam_detector/services/database_service.dart';
import 'package:sms_spam_detector/services/sms_sync_service.dart';
import 'package:sms_spam_detector/screens/tagged_users_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _inferenceService = OnnxInferenceService();
  late SmsSyncService _smsSyncService;
  final DatabaseService _dbService = DatabaseService();

  // Data Sources (Now queried from DB)
  List<Map<String, dynamic>> _inboxMessages = [];
  List<Map<String, dynamic>> _spamMessages = [];
  Set<String> _taggedSenders = {};
  bool _isLoading = true;

  final TextEditingController _msgController = TextEditingController();
  bool _hasPermission = false;
  Timer? _heartbeatTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _smsSyncService = SmsSyncService(_inferenceService);
    // Load existing messages immediately so user sees something
    _refreshUI();
    _initService();
  }

  Future<void> _initService() async {
    try {
      debugPrint("🔄 HomeScreen: Starting services initialization...");

      // 1. Initialize ONNX
      debugPrint("🔄 HomeScreen: Initializing ONNX...");
      await _inferenceService.initialize();
      debugPrint("✅ HomeScreen: ONNX initialized.");

      // 2. Request Permissions
      debugPrint("🔄 HomeScreen: Requesting permissions...");
      await _requestPermissions();
      debugPrint("✅ HomeScreen: Permissions checked: $_hasPermission");

      // 3. Start Sync if permitted
      if (_hasPermission) {
        debugPrint(
          "🔄 HomeScreen: Permission granted. Starting initial sync...",
        );

        await _performSyncAndRefresh();
        _startHeartbeat();
      }
    } catch (e, stackTrace) {
      debugPrint("❌ HomeScreen: Error initializing services: $e");
      debugPrint(stackTrace.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _requestPermissions() async {
    debugPrint("🔄 HomeScreen: Checking SMS permission...");
    final status = await Permission.sms.status;

    if (status.isGranted) {
      debugPrint("✅ HomeScreen: Permission already granted.");
      setState(() => _hasPermission = true);
    } else {
      debugPrint("🔄 HomeScreen: Requesting permission dialog...");
      final result = await Permission.sms.request();
      debugPrint("HomeScreen: Permission request result: $result");
      setState(() => _hasPermission = result.isGranted);
    }
  }

  Future<void> _performSyncAndRefresh() async {
    if (!mounted) return;
    // Don't set _isLoading = true here, it blocks the UI.
    // Just sync in background and refresh when done.

    try {
      debugPrint("🏠 HomeScreen: Starting Sync...");
      await _smsSyncService.syncMessages();
      debugPrint("🏠 HomeScreen: Sync finished. Refreshing UI...");
      await _refreshUI();
    } catch (e) {
      debugPrint("❌ HomeScreen: Error in _performSyncAndRefresh: $e");
    }
  }

  Future<void> _refreshUI() async {
    debugPrint("🏠 HomeScreen: querying DB for UI...");
    final inbox = await _dbService.getMessagesBySection('inbox');
    final spam = await _dbService.getMessagesBySection('spam');
    final tagged = await _dbService.getAllTaggedSenders();

    if (mounted) {
      setState(() {
        _inboxMessages = inbox;
        _spamMessages = spam;
        _taggedSenders = tagged;
        _isLoading = false; // Data is ready
      });
    }
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 05), (
      timer,
    ) async {
      if (_hasPermission) {
        // Run sync silently (no loading spinner)
        debugPrint("💓 Sync Heartbeat...");
        await _smsSyncService.syncMessages();
        await _refreshUI();
      }
    });
  }

  @override
  void dispose() {
    _heartbeatTimer?.cancel();
    _inferenceService.dispose();
    _tabController.dispose();
    _msgController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SMS Spam Detector'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync),
            tooltip: "Sync Now",
            onPressed: () async {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text("Starting Sync...")));
              await _performSyncAndRefresh();
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text("Sync Complete")));
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
            onSelected: (value) async {
              if (value == 'about') {
                showDialog(
                  context: context,
                  builder: (context) => const AlertDialog(
                    title: Text('About'),
                    content: Text('AMITH VA APP'),
                  ),
                );
              } else if (value == 'tagged_users') {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const TaggedUsersScreen(),
                  ),
                );
                // Refresh UI when coming back, in case we unblocked someone
                _refreshUI();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'about', child: Text('About')),
              const PopupMenuItem(
                value: 'tagged_users',
                child: Text('Tagged Users'),
              ),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Inbox'),
            Tab(text: 'Spam'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Permission Status
          if (!_hasPermission)
            Container(
              color: Colors.orange,
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  const Icon(Icons.warning, color: Colors.white),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'SMS permission required to read messages',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                  TextButton(
                    onPressed: _requestPermissions,
                    child: const Text(
                      'Grant',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),

          // Input Area for Manual Testing

          // Lists
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildList(_inboxMessages, Colors.green, false),
                _buildList(_spamMessages, Colors.red, true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(
    List<Map<String, dynamic>> messages,
    Color color,
    bool isSpamList,
  ) {
    if (_isLoading && messages.isEmpty) {
      // Only show loader if we have NO data.
      // If we have data but are syncing, just show the data.
      return const Center(child: CircularProgressIndicator());
    }
    if (messages.isEmpty) {
      return const Center(child: Text("No messages"));
    }
    return ListView.builder(
      itemCount: messages.length,
      itemBuilder: (ctx, i) {
        final message = messages[i];
        final sender = message['sender_id'] ?? 'Unknown';
        final body = message['body'] ?? '';
        final score = message['score']?.toStringAsFixed(2) ?? 'N/A';
        final uid = message['message_id']; // Use message_id as key

        final isTagged = _taggedSenders.contains(sender);

        final key = ValueKey(uid ?? "$sender$i");

        return Dismissible(
          key: key,
          direction: isTagged
              ? DismissDirection
                    .none // Disable swipe if already tagged
              : (isSpamList
                    ? DismissDirection.horizontal
                    : DismissDirection.startToEnd),
          confirmDismiss: (direction) async {
            if (uid == null) return false;

            // Move Logic
            if ((isSpamList && direction == DismissDirection.endToStart) ||
                (!isSpamList && direction == DismissDirection.startToEnd)) {
              final newStatus = isSpamList ? 'inbox' : 'spam';
              await _dbService.updateMessageStatus(uid, newStatus);
              await _refreshUI();
              return true;
            }

            // Tag Logic (Spam List + Swipe Right)
            if (isSpamList && direction == DismissDirection.startToEnd) {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Block Sender?'),
                  content: Text('Future msgs from $sender will be spam.'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text(
                        'Block',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
              );
              if (confirmed == true) {
                await _dbService.tagSender(sender);
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text("Blocked $sender")));
                }
                return false;
              }
              return false;
            }
            return false;
          },
          background: Container(
            color: Colors.red,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Icon(
              isSpamList ? Icons.block : Icons.report,
              color: Colors.white,
            ),
          ),
          secondaryBackground: Container(
            color: Colors.green,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: const Icon(Icons.move_to_inbox, color: Colors.white),
          ),
          child: Card(
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            color: isTagged ? Colors.red.shade50 : null,
            child: ListTile(
              leading: Icon(
                isTagged ? Icons.block : Icons.message,
                color: isTagged ? Colors.red : color,
              ),
              title: Text(
                body,
                style: isTagged ? const TextStyle(color: Colors.red) : null,
              ),
              subtitle: Text(
                isTagged
                    ? 'From: $sender (BLOCKED) • Score: $score'
                    : 'From: $sender • Score: $score',
              ),
              onLongPress: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Delete Message?'),
                    content: const Text(
                      'This will hide the message from the list.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () async {
                          Navigator.pop(context); // Close dialog
                          if (uid != null) {
                            await _dbService.softDeleteMessage(uid);
                            await _refreshUI();
                          }
                        },
                        child: const Text(
                          'Delete',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
