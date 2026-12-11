
import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_service.dart';

class PresenceService {
  PresenceService._();

  static final PresenceService _instance =
      PresenceService._();

  factory PresenceService() => _instance;
  final SupabaseClient _client = SupabaseService.client;

  RealtimeChannel? _channel;
  bool _showOnlineStatus = true;

  final StreamController<Set<String>> _onlineUsersController =
      StreamController<Set<String>>.broadcast();
  Set<String> _latestOnlineUsers = {};

Set<String> get currentOnlineUsers => _latestOnlineUsers;

  Stream<Set<String>> get onlineUsers =>
      _onlineUsersController.stream;

  // Publish the current online users from Realtime Presence.
  void _publishOnlineUsers() {
    final channel = _channel;

    if (channel == null || _onlineUsersController.isClosed) {
      return;
    }

    final onlineUsers = <String>{};

    for (final state in channel.presenceState()) {
      for (final presence in state.presences) {
        final userId = presence.payload['user_id']?.toString();

        if (userId != null) {
          onlineUsers.add(userId);
        }
      }
    }

    _latestOnlineUsers = onlineUsers;
_onlineUsersController.add(_latestOnlineUsers);
  }

  // Connect to the shared online-presence channel.
  Future<void> connect() async {
    if (_channel != null) return;

    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in.');
    }

    final profile = await _client
        .from('profiles')
        .select('show_online_status')
        .eq('id', user.id)
        .maybeSingle();

    _showOnlineStatus =
    profile?['show_online_status'] as bool? ?? true;

    final channel = _client.channel(
      'safe-space-online-users',
      opts: const RealtimeChannelConfig(
        private: true,
      ),
    );

    _channel = channel;

    channel
        .onPresenceSync((_) {
          _publishOnlineUsers();
        })
        .onPresenceJoin((_) {
          _publishOnlineUsers();
        })
        .onPresenceLeave((_) {
          _publishOnlineUsers();
        })
        .subscribe((status, error) async {
          if (status == RealtimeSubscribeStatus.subscribed) {
            if (_showOnlineStatus) {
              await channel.track({
                'user_id': user.id,
                'online_at':
                    DateTime.now().toUtc().toIso8601String(),
              });
            }

            _publishOnlineUsers();
          }
        });
  }
  // Update the member's last-seen timestamp.
Future<void> updateLastSeen() async {
  if (!_showOnlineStatus) return;

  final user = _client.auth.currentUser;

  if (user == null) return;

  await _client
      .from('profiles')
      .update({
        'last_seen_at': DateTime.now().toUtc().toIso8601String(),
      })
      .eq('id', user.id);
}
  Future<void> setOnlineStatus(bool enabled) async {
  final user = _client.auth.currentUser;

  if (user == null) {
    throw Exception('You must be logged in.');
  }

  await _client
      .from('profiles')
      .update({
        'show_online_status': enabled,
      })
      .eq('id', user.id);

  _showOnlineStatus = enabled;

  final channel = _channel;

  if (channel == null) return;

  if (enabled) {
    await channel.track({
      'user_id': user.id,
      'online_at': DateTime.now().toUtc().toIso8601String(),
    });
  } else {
    await channel.untrack();
  }
  }

  // Disconnect from the presence channel.
  Future<void> disconnect() async {
    final channel = _channel;

    if (channel == null) return;

    _channel = null;
    try {
  await updateLastSeen();
} catch (error) {
  // Keep disconnect working if the timestamp update fails.
    }

    try {
      await channel.untrack();
    } catch (_) {
      // The connection may already have been lost.
    }

    await _client.removeChannel(channel);

    if (!_onlineUsersController.isClosed) {
      _latestOnlineUsers = {};
_onlineUsersController.add(_latestOnlineUsers);
    }
  }
}
