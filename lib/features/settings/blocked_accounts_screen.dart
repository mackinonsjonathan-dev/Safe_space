
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_service.dart';

class BlockedAccountsScreen extends StatefulWidget {
  const BlockedAccountsScreen({super.key});

  @override
  State<BlockedAccountsScreen> createState() =>
      _BlockedAccountsScreenState();
}

class _BlockedAccountsScreenState
    extends State<BlockedAccountsScreen> {
  final SupabaseClient _client = SupabaseService.client;

  List<Map<String, dynamic>> _blockedUsers = [];

  bool _isLoading = true;
  String? _errorMessage;
  String? _unblockingUserId;

  @override
  void initState() {
    super.initState();
    _loadBlockedUsers();
  }

  Future<void> _loadBlockedUsers() async {
    try {
      final user = _client.auth.currentUser;

      if (user == null) {
        throw Exception('You must be logged in.');
      }

      final blocks = await _client
          .from('user_blocks')
          .select('blocked_id')
          .eq('blocker_id', user.id);

      final blockedIds = blocks
          .map((row) => row['blocked_id'] as String)
          .toList();

      if (blockedIds.isEmpty) {
        if (!mounted) return;

        setState(() {
          _blockedUsers = [];
          _isLoading = false;
          _errorMessage = null;
        });
        return;
      }

      final profiles = await _client
          .from('profiles')
          .select('id, username, display_name, avatar_url')
          .inFilter('id', blockedIds);

      if (!mounted) return;

      setState(() {
        _blockedUsers =
            List<Map<String, dynamic>>.from(profiles);
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = error.toString();
      });
    }
  }

  Future<void> _unblockUser(
    String userId,
    String displayName,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Unblock account?'),
          content: Text(
            'Are you sure you want to unblock $displayName?',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              child: const Text('Unblock'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    setState(() {
      _unblockingUserId = userId;
    });

    try {
      final currentUser = _client.auth.currentUser;

      if (currentUser == null) {
        throw Exception('You must be logged in.');
      }

      await _client
          .from('user_blocks')
          .delete()
          .eq('blocker_id', currentUser.id)
          .eq('blocked_id', userId);

      if (!mounted) return;

      setState(() {
        _blockedUsers.removeWhere(
          (profile) => profile['id'] == userId,
        );
        _unblockingUserId = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$displayName has been unblocked.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _unblockingUserId = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not unblock account: $error'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Blocked Accounts'),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_errorMessage!),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _loadBlockedUsers,
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                )
              : _blockedUsers.isEmpty
                  ? const Center(
                      child: Text(
                        'You have not blocked anyone.',
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadBlockedUsers,
                      child: ListView.builder(
                        itemCount: _blockedUsers.length,
                        itemBuilder: (context, index) {
                          final profile =
                              _blockedUsers[index];

                          final userId =
                              profile['id'].toString();

                          final username =
                              profile['username'] as String? ??
                                  'Unknown user';

                          final displayName =
                              profile['display_name'] as String? ??
                                  username;

                          final avatarUrl =
                              profile['avatar_url'] as String?;

                          final isUnblocking =
                              _unblockingUserId == userId;

                          return ListTile(
                            leading: CircleAvatar(
                              backgroundImage:
                                  avatarUrl != null &&
                                          avatarUrl.isNotEmpty
                                      ? NetworkImage(avatarUrl)
                                      : null,
                              child: avatarUrl == null ||
                                      avatarUrl.isEmpty
                                  ? const Icon(Icons.person)
                                  : null,
                            ),
                            title: Text(displayName),
                            subtitle: Text('@$username'),
                            trailing: OutlinedButton(
                              onPressed: _unblockingUserId != null
                                  ? null
                                  : () => _unblockUser(
                                        userId,
                                        displayName,
                                      ),
                              child: isUnblocking
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child:
                                          CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text('Unblock'),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
