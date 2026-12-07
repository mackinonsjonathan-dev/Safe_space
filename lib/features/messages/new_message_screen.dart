
import 'package:flutter/material.dart';

import 'message_service.dart';
import 'chat_screen.dart';

class NewMessageScreen extends StatefulWidget {
  const NewMessageScreen({super.key});

  @override
  State<NewMessageScreen> createState() =>
      _NewMessageScreenState();
}

class _NewMessageScreenState extends State<NewMessageScreen> {
  final MessageService _messageService = MessageService();
  final TextEditingController _searchController =
      TextEditingController();

  List<Map<String, dynamic>> members = [];

  bool isLoading = false;
  bool isOpeningChat = false;

  Future<void> searchMembers(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        members = [];
        isLoading = false;
      });
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final results =
          await _messageService.searchMembers(query);

      if (!mounted) return;

      setState(() {
        members = results;
        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Search failed: $error'),
        ),
      );
    }
  }

  Future<void> openChat(
    Map<String, dynamic> member,
  ) async {
    if (isOpeningChat) return;

    setState(() {
      isOpeningChat = true;
    });

    try {
      final conversationId =
          await _messageService.getOrCreateConversation(
        member['id'].toString(),
      );

      if (!mounted) return;

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ChatScreen(
            conversationId: conversationId,
            otherUserName:
                (member['display_name'] ??
                        member['username'] ??
                        'Member')
                    .toString(),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not open chat: $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isOpeningChat = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('New message'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              onChanged: searchMembers,
              decoration: InputDecoration(
                hintText: 'Search members...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),

          Expanded(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : members.isEmpty
                    ? const Center(
                        child: Text(
                          'Search for a member to start chatting.',
                        ),
                      )
                    : ListView.builder(
                        itemCount: members.length,
                        itemBuilder: (context, index) {
                          final member = members[index];

                          final avatarUrl =
                              member['avatar_url']?.toString();

                          final name =
                              (member['display_name'] ??
                                      member['username'] ??
                                      'Member')
                                  .toString();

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
                            title: Text(name),
                            subtitle: Text(
                              '@${member['username'] ?? ''}',
                            ),
                            trailing: const Icon(
                              Icons.chevron_right,
                            ),
                            onTap: isOpeningChat
                                ? null
                                : () => openChat(member),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
