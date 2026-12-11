import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_service.dart';
import '../messages/presence_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final SupabaseClient _client = SupabaseService.client;
  final PresenceService _presenceService = PresenceService();

  bool _showOnlineStatus = true;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final user = _client.auth.currentUser;

      if (user == null) return;

      final profile = await _client
          .from('profiles')
          .select('show_online_status')
          .eq('id', user.id)
          .single();

      if (!mounted) return;

      setState(() {
        _showOnlineStatus =
            profile['show_online_status'] as bool? ?? true;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load settings: $error')),
      );
    }
  }

  Future<void> _toggleOnlineStatus(bool value) async {
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
    });

    try {
      await _presenceService.setOnlineStatus(value);

      if (!mounted) return;

      setState(() {
        _showOnlineStatus = value;
        _isSaving = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update privacy setting: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                SwitchListTile(
                  value: _showOnlineStatus,
                  onChanged: _isSaving ? null : _toggleOnlineStatus,
                  title: const Text('Show online status'),
                  subtitle: const Text(
                    'Allow other members to see when you are online '
                    'and your last seen status.',
                  ),
                  secondary: const Icon(Icons.circle_outlined),
                ),
                if (_isSaving)
                  const LinearProgressIndicator(),
              ],
            ),
    );
  }
}
