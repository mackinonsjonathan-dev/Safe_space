
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_service.dart';

class MessageService {
  final SupabaseClient _client = SupabaseService.client;

    // Get the current authenticated user.
  String get _currentUserId {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in to use messaging.');
    }

    return user.id;
  }

  // Create a conversation or retrieve an existing one.
  Future<String> getOrCreateConversation(
    String otherUserId,
  ) async {
    final userId = _currentUserId;

    if (userId == otherUserId) {
      throw Exception('You cannot message yourself.');
    }
        final isBlocked = await _client.rpc(
      'is_user_blocked',
      params: {
        'p_other_user_id': otherUserId,
      },
    );

    if (isBlocked == true) {
      throw Exception(
        'Messaging is unavailable because one of the participants has blocked the other.',
      );
    }

    final ids = [userId, otherUserId]..sort();

    try {
      final existing = await _client
          .from('conversations')
          .select('id')
          .eq('user_one_id', ids[0])
          .eq('user_two_id', ids[1])
          .maybeSingle();

      if (existing != null) {
        return existing['id'].toString();
      }

      final created = await _client
          .from('conversations')
          .insert({
            'user_one_id': ids[0],
            'user_two_id': ids[1],
          })
          .select('id')
          .single();

      return created['id'].toString();
    } catch (error) {
      throw Exception('Failed to open conversation: $error');
    }
  }

  // Search for members to start a new conversation.
  Future<List<Map<String, dynamic>>> searchMembers(
    String query,
  ) async {
    final userId = _currentUserId;
    final searchQuery = query.trim();

    if (searchQuery.isEmpty) {
      return [];
    }

    try {
      final response = await _client
          .from('profiles')
          .select('id, username, display_name, avatar_url')
          .neq('id', userId)
          .or(
            'username.ilike.%$searchQuery%,'
            'display_name.ilike.%$searchQuery%',
          )
          .limit(20);

      return List<Map<String, dynamic>>.from(response);
    } catch (error) {
      throw Exception('Failed to search members: $error');
    }
  }
  
  // Fetch conversations belonging to the current user.
  Future<List<Map<String, dynamic>>> fetchConversations() async {
    final userId = _currentUserId;

    try {
      final response = await _client
          .from('conversations')
          .select('id, user_one_id, user_two_id, created_at')
          .or(
            'user_one_id.eq.$userId,user_two_id.eq.$userId',
          )
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (error) {
      throw Exception('Failed to fetch conversations: $error');
    }
  }

  
  // Fetch conversations with the other user's profile and latest message.
  Future<List<Map<String, dynamic>>> fetchInbox() async {
    final userId = _currentUserId;

    try {
      final conversations = await fetchConversations();

      final inbox = await Future.wait(
        conversations.map((conversation) async {
          final otherUserId =
              conversation['user_one_id'] == userId
                  ? conversation['user_two_id'].toString()
                  : conversation['user_one_id'].toString();

          final profile = await _client
              .from('profiles')
              .select(
              'username, display_name, avatar_url, '
              'last_seen_at, show_online_status',
)
              .eq('id', otherUserId)
              .maybeSingle();

          final latestMessage = await _client
              .from('messages')
              .select('content, created_at')
              .eq('conversation_id', conversation['id'])
              .order('created_at', ascending: false)
              .limit(1)
              .maybeSingle();
          
          final unreadMessages = await _client
          .from('messages')
          .select('id')
          .eq('conversation_id', conversation['id'])
          .neq('sender_id', userId)
          .isFilter('read_at', null);

          return {
            'id': conversation['id'].toString(),
            'unread_count': unreadMessages.length,
            'other_user_id': otherUserId,
            'name': profile?['display_name'] ??
                profile?['username'] ??
                'Member',
            'last_seen_at': profile?['last_seen_at'],
            'show_online_status':
             profile?['show_online_status'] ?? true,
            'last_message':
                latestMessage?['content'] ?? 'Start a conversation',
            'created_at':
                latestMessage?['created_at'] ??
                conversation['created_at'],
          };
        }),
      );

      return inbox;
    } catch (error) {
      throw Exception('Failed to fetch inbox: $error');
    }
  }
  

  // Fetch messages belonging to one conversation.
  Future<List<Map<String, dynamic>>> fetchMessages(
    String conversationId,
  ) async {
    try {
      final response = await _client
          .from('messages')
          .select(
            'id, conversation_id, sender_id, content, created_at, read_at',
          )
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: true);

      return List<Map<String, dynamic>>.from(response);
    } catch (error) {
      throw Exception('Failed to fetch messages: $error');
    }
  }

  // Send a message.
  Future<void> sendMessage({
    required String conversationId,
    required String content,
  }) async {
    final userId = _currentUserId;
    final trimmedContent = content.trim();

    if (trimmedContent.isEmpty) {
      throw Exception('Message cannot be empty.');
    }

    if (trimmedContent.length > 5000) {
      throw Exception('Message is too long.');
    }

    try {
      await _client.from('messages').insert({
        'conversation_id': conversationId,
        'sender_id': userId,
        'content': trimmedContent,
      });
    } catch (error) {
      throw Exception('Failed to send message: $error');
    }
  }
  // Mark all received messages in a conversation as read.
Future<void> markConversationAsRead(
  String conversationId,
) async {
  final userId = _currentUserId;

  try {
    await _client
        .from('messages')
        .update({
          'read_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('conversation_id', conversationId)
        .neq('sender_id', userId)
        .isFilter('read_at', null);
  } catch (error) {
    throw Exception('Failed to mark conversation as read: $error');
  }
}

  // Mark a received message as read.
  Future<void> markMessageAsRead({
    required String messageId,
    required String conversationId,
  }) async {
    try {
      await _client
          .from('messages')
          .update({
            'read_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', messageId)
          .eq('conversation_id', conversationId);
    } catch (error) {
      throw Exception('Failed to mark message as read: $error');
    }
  }

  // Listen for live message changes in a conversation.
  Stream<List<Map<String, dynamic>>> watchMessages(
    String conversationId,
  ) {
    return _client
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true);
  }
}
