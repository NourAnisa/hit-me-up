import 'package:flutter/material.dart';
import '../services/api_client.dart';
import 'chat_screen.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  List<Map<String, dynamic>> _users = [];
  String? _country;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await apiClient.discoverUsers(country: _country);
      if (mounted) setState(() => _users = res);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openChat(Map<String, dynamic> profile) async {
    try {
      final conv = await apiClient.getOrCreateConversation(profile['id'] as String);
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            conversationId: conv['id'] as String,
            peerUserId: profile['id'] as String,
            peerName: (profile['display_name'] as String?)?.isNotEmpty == true
                ? profile['display_name'] as String
                : profile['username'] as String,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Discover'),
        actions: [
          DropdownButton<String?>(
            value: _country,
            underline: const SizedBox.shrink(),
            hint: const Text('All'),
            items: const [
              DropdownMenuItem(value: null, child: Text('Semua Negara')),
              DropdownMenuItem(value: 'ID', child: Text('Indonesia (ID)')),
              DropdownMenuItem(value: 'JP', child: Text('Japan (JP)')),
              DropdownMenuItem(value: 'US', child: Text('USA (US)')),
              DropdownMenuItem(value: 'MY', child: Text('Malaysia (MY)')),
            ],
            onChanged: (v) {
              setState(() => _country = v);
              _load();
            },
          ),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _users.isEmpty
              ? const Center(child: Text('Belum ada user aktif di filter ini.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    itemCount: _users.length,
                    itemBuilder: (_, i) {
                      final item = _users[i];
                      final p = Map<String, dynamic>.from(item['profile'] as Map);
                      final online = item['online'] == true;
                      return ListTile(
                        leading: Stack(
                          children: [
                            CircleAvatar(
                              child: Text((p['username'] as String).substring(0, 1).toUpperCase()),
                            ),
                            if (online)
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 11,
                                  height: 11,
                                  decoration: BoxDecoration(
                                    color: Colors.green,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 2),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        title: Text(p['display_name']?.toString().isNotEmpty == true
                            ? p['display_name'].toString()
                            : p['username'].toString()),
                        subtitle: Text('${p['country_code']} • ${p['bio'] ?? ''}'),
                        trailing: FilledButton.tonal(
                          onPressed: () => _openChat(p),
                          child: const Text('Chat'),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
