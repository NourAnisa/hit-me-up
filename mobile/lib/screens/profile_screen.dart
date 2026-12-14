import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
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
        _displayName.text = me['display_name']?.toString() ?? '';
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profil disimpan!')));
    }
  }

  Future<void> _deleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus Akun Permanen?'),
        content: const Text('Semua profil, riwayat chat, dan skor game akan dihapus permanen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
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
    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Settings')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _displayName,
                  decoration: const InputDecoration(labelText: 'Nama Tampilan', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bio,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Bio', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _country,
                  decoration: const InputDecoration(labelText: 'Negara', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'ID', child: Text('Indonesia (ID)')),
                    DropdownMenuItem(value: 'JP', child: Text('Japan (JP)')),
                    DropdownMenuItem(value: 'US', child: Text('United States (US)')),
                    DropdownMenuItem(value: 'MY', child: Text('Malaysia (MY)')),
                  ],
                  onChanged: (v) => setState(() => _country = v ?? 'ID'),
                ),
                SwitchListTile(
                  value: _notifications,
                  onChanged: (v) => setState(() => _notifications = v),
                  title: const Text('Notifikasi Pesan'),
                ),
                const SizedBox(height: 8),
                FilledButton(onPressed: _save, child: const Text('Simpan Perubahan')),
                const Divider(height: 32),
                OutlinedButton.icon(
                  onPressed: () => Supabase.instance.client.auth.signOut(),
                  icon: const Icon(Icons.logout),
                  label: const Text('Keluar'),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                  onPressed: _deleteAccount,
                  icon: const Icon(Icons.delete_forever),
                  label: const Text('Hapus Akun Permanen'),
                ),
              ],
            ),
    );
  }
}
