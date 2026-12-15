
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_service.dart';
import '../messages/presence_service.dart';
import 'blocked_accounts_screen.dart';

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
  bool _isDeleting = false;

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

  Future<void> _showChangePasswordDialog() async {
    final currentPasswordController = TextEditingController();
    final passwordController = TextEditingController();
    final confirmController = TextEditingController();

    String? errorMessage;
    bool isSaving = false;

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Change password'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: currentPasswordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Current password',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'New password',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: confirmController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Confirm new password',
                    ),
                  ),
                  if (errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      errorMessage!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final currentPassword =
                              currentPasswordController.text;
                          final password = passwordController.text;
                          final confirmation = confirmController.text;

                          if (currentPassword.isEmpty ||
                              password.isEmpty ||
                              confirmation.isEmpty) {
                            setDialogState(() {
                              errorMessage = 'Please fill in all fields.';
                            });
                            return;
                          }

                          if (password != confirmation) {
                            setDialogState(() {
                              errorMessage = 'Passwords do not match.';
                            });
                            return;
                          }

                          setDialogState(() {
                            isSaving = true;
                            errorMessage = null;
                          });

                          try {
                            await _client.auth.updateUser(
                              UserAttributes(
                                password: password,
                                currentPassword: currentPassword,
                              ),
                            );

                            if (!mounted) return;

                            Navigator.pop(dialogContext);

                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Password updated successfully.',
                                ),
                              ),
                            );
                          } catch (error) {
                            setDialogState(() {
                              isSaving = false;
                              errorMessage =
                                  'Password update failed: $error';
                            });
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('Update password'),
                ),
              ],
            );
          },
        );
      },
    );

    currentPasswordController.dispose();
    passwordController.dispose();
    confirmController.dispose();
  }

  Future<void> _showDeleteAccountDialog() async {
    final confirmationController = TextEditingController();
    String? errorMessage;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Delete account permanently?'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'This permanently deletes your account and its '
                    'associated data and uploaded files. This action '
                    'cannot be undone.',
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Type DELETE MY ACCOUNT to confirm:',
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: confirmationController,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: 'DELETE MY ACCOUNT',
                    ),
                  ),
                  if (errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errorMessage!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    if (confirmationController.text.trim() !=
                        'DELETE MY ACCOUNT') {
                      setDialogState(() {
                        errorMessage =
                            'The confirmation phrase does not match.';
                      });
                      return;
                    }

                    Navigator.pop(dialogContext, true);
                  },
                  child: const Text('Continue'),
                ),
              ],
            );
          },
        );
      },
    );

    confirmationController.dispose();

    if (confirmed == true) {
      await _deleteAccount();
    }
  }

  Future<void> _deleteAccount() async {
    if (_isDeleting) return;

    setState(() {
      _isDeleting = true;
    });

    try {
      final response = await _client.functions.invoke(
        'delete-account',
        body: {
          'confirmation': 'DELETE MY ACCOUNT',
        },
      );

      final responseData = response.data;

      if (responseData is! Map ||
          responseData['success'] != true) {
        throw Exception('The server did not confirm account deletion.');
      }

      // The account has been deleted by the Edge Function.
      // Sign out locally so the app returns to authentication.
      await _client.auth.signOut();
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isDeleting = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Account deletion failed: $error'),
        ),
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
                const Divider(),

                ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: const Text('Change password'),
                  subtitle: const Text('Update your account password'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _showChangePasswordDialog,
                ),
                const Divider(),

                ListTile(
                  leading: const Icon(Icons.block_outlined),
                  title: const Text('Blocked accounts'),
                  subtitle: const Text('Manage accounts you have blocked'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            const BlockedAccountsScreen(),
                      ),
                    );
                  },
                ),
                const Divider(),

                ListTile(
                  leading: const Icon(
                    Icons.delete_forever_outlined,
                    color: Colors.red,
                  ),
                  title: const Text(
                    'Delete account',
                    style: TextStyle(color: Colors.red),
                  ),
                  subtitle: const Text(
                    'Permanently delete your account and data',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  enabled: !_isDeleting,
                  onTap: _showDeleteAccountDialog,
                ),

                if (_isSaving || _isDeleting)
                  const LinearProgressIndicator(),
              ],
            ),
    );
  }
}
