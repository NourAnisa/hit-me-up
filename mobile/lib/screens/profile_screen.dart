import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart';
import '../services/api_client.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _displayName = TextEditingController();
  final _bio = TextEditingController();
  String _country = 'ID';
  bool _notifications = true;
  bool _loading = true;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final me = await apiClient.getMe();
      if (!mounted) return;
      setState(() {
        _displayName.text = me['display_name']?.toString() ?? me['username']?.toString() ?? '';
        _bio.text = me['bio']?.toString() ?? '';
        _country = (me['country_code']?.toString() ?? 'ID').trim();
        _notifications = me['notifications_enabled'] != false;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    await apiClient.updateMe({
      'display_name': _displayName.text.trim(),
      'bio': _bio.text.trim(),
      'country_code': _country,
      'notifications_enabled': _notifications,
    });
    if (mounted) {
      setState(() => _editing = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated!')));
    }
  }

  Future<void> _deleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Account Permanently?'),
        content: const Text('All profile data, chats, and game scores will be permanently deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await apiClient.deleteMe();
    await Supabase.instance.client.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: kHitMeUpOrange));
    }

    final name = _displayName.text.isEmpty ? 'User' : _displayName.text;
    final status = _bio.text.isEmpty ? 'Shall we talk? :)' : _bio.text;

    return Container(
      color: const Color(0xFFF3F3F3),
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Iconic Hit Me Up Popularity Profile Card
          Card(
            color: Colors.white,
            elevation: 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            child: Stack(
              children: [
                // Top-left popularity ribbon
                Positioned(
                  top: 12,
                  left: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: const BoxDecoration(
                      color: Color(0xFFC2185B),
                      borderRadius: BorderRadius.only(
                        topRight: Radius.circular(6),
                        bottomRight: Radius.circular(6),
                      ),
                    ),
                    child: const Text(
                      'STARTER',
                      style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                // Top-right EDIT button
                Positioned(
                  top: 8,
                  right: 10,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                      minimumSize: const Size(0, 28),
                    ),
                    onPressed: () => setState(() => _editing = !_editing),
                    child: Text(_editing ? 'CANCEL' : 'EDIT', style: const TextStyle(fontSize: 12)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
                  child: Column(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: kHitMeUpOrange, width: 2.5),
                            ),
                            child: CircleAvatar(
                              radius: 42,
                              backgroundColor: kHitMeUpNavy,
                              child: Text(
                                name.substring(0, 1).toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 34,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            right: -6,
                            bottom: -4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFC2185B),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                              child: const Text(
                                'Hey!',
                                style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 6),
                      Text(status, style: const TextStyle(fontSize: 14, color: Colors.black54)),
                      const Divider(height: 28),
                      if (_editing) ...[
                        TextField(
                          controller: _displayName,
                          decoration: const InputDecoration(labelText: 'Display Name', border: OutlineInputBorder()),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _bio,
                          maxLines: 2,
                          decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: _country,
                          decoration: const InputDecoration(labelText: 'Country', border: OutlineInputBorder()),
                          items: const [
                            DropdownMenuItem(value: 'ID', child: Text('Indonesia (ID)')),
                            DropdownMenuItem(value: 'JP', child: Text('Japan (JP)')),
                            DropdownMenuItem(value: 'US', child: Text('United States (US)')),
                            DropdownMenuItem(value: 'MY', child: Text('Malaysia (MY)')),
                          ],
                          onChanged: (v) => setState(() => _country = v ?? 'ID'),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: kHitMeUpOrange),
                            onPressed: _save,
                            child: const Text('Save Profile'),
                          ),
                        ),
                      ] else ...[
                        _InfoRow(label: 'Country', value: _country),
                        const SizedBox(height: 10),
                        _InfoRow(label: 'Notifications', value: _notifications ? 'Enabled' : 'Muted'),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: Colors.white,
            elevation: 0,
            child: Column(
              children: [
                SwitchListTile(
                  value: _notifications,
                  activeThumbColor: kHitMeUpOrange,
                  onChanged: (v) {
                    setState(() => _notifications = v);
                    apiClient.updateMe({'notifications_enabled': v});
                  },
                  title: const Text('Push Notifications'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Sign Out'),
                  onTap: () => Supabase.instance.client.auth.signOut(),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_forever, color: Colors.red),
                  title: const Text('Delete Account Permanently', style: TextStyle(color: Colors.red)),
                  onTap: _deleteAccount,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 110, child: Text(label, style: const TextStyle(color: Colors.grey, fontSize: 14))),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500))),
      ],
    );
  }
}
