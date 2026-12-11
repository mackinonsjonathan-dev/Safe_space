import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_service.dart';

class ReportService {
  final SupabaseClient _client = SupabaseService.client;

  Future<void> reportPost({
    required String postId,
    required String reason,
    String? details,
  }) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in to report a post.');
    }

    await _client.from('post_reports').insert({
      'post_id': postId,
      'reporter_id': user.id,
      'reason': reason,
      'details': details,
    });
  }
}
