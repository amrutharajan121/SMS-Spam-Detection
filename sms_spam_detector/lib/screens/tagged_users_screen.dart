import 'package:flutter/material.dart';
import 'package:sms_spam_detector/services/database_service.dart';

class TaggedUsersScreen extends StatefulWidget {
  const TaggedUsersScreen({super.key});

  @override
  State<TaggedUsersScreen> createState() => _TaggedUsersScreenState();
}

class _TaggedUsersScreenState extends State<TaggedUsersScreen> {
  final DatabaseService _dbService = DatabaseService();
  List<String> _taggedUsers = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTaggedUsers();
  }

  Future<void> _loadTaggedUsers() async {
    final taggedSet = await _dbService.getAllTaggedSenders();
    if (mounted) {
      setState(() {
        _taggedUsers = taggedSet.toList();
        _isLoading = false;
      });
    }
  }

  Future<void> _unblockUser(String sender) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Unblock User?"),
        content: Text(
          "Are you sure you want to unblock $sender? \n\nThey will no longer be automatically marked as spam.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Unblock", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _dbService.untagSender(sender);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("$sender unblocked.")));
        _loadTaggedUsers(); // Refresh list
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Blocked Users')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _taggedUsers.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(
                    Icons.check_circle_outline,
                    size: 64,
                    color: Colors.green,
                  ),
                  SizedBox(height: 16),
                  Text("No blocked users."),
                ],
              ),
            )
          : ListView.builder(
              itemCount: _taggedUsers.length,
              itemBuilder: (context, index) {
                final sender = _taggedUsers[index];
                return ListTile(
                  leading: const Icon(Icons.block, color: Colors.red),
                  title: Text(sender),
                  subtitle: const Text("Long press to unblock"),
                  onLongPress: () => _unblockUser(sender),
                );
              },
            ),
    );
  }
}
