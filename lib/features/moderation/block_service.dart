
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_service.dart';

class BlockService {
  final SupabaseClient _client = SupabaseService.client;

  Future<void> blockUser({
    required String blockedUserId,
  }) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in to block a user.');
    }

    if (user.id == blockedUserId) {
      throw Exception('You cannot block your own account.');
    }

    await _client.from('user_blocks').insert({
      'blocker_id': user.id,
      'blocked_id': blockedUserId,
    });
  }

  Future<void> unblockUser({
    required String blockedUserId,
  }) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in.');
    }

    await _client
        .from('user_blocks')
        .delete()
        .eq('blocker_id', user.id)
        .eq('blocked_id', blockedUserId);
  }

  Future<bool> isUserBlocked({
    required String blockedUserId,
  }) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      return false;
    }

    final result = await _client
        .from('user_blocks')
        .select('id')
        .eq('blocker_id', user.id)
        .eq('blocked_id', blockedUserId)
        .maybeSingle();

    return result != null;
  }
}
