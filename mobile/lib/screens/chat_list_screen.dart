import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart';
import '../services/api_client.dart';
import 'chat_screen.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  List<Map<String, dynamic>> _convs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await apiClient.listConversations();
      if (mounted) setState(() => _convs = list);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final myId = Supabase.instance.client.auth.currentUser?.id ?? '';
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: kHitMeUpOrange));
    }
    if (_convs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.back_hand_outlined, size: 52, color: kHitMeUpOrange.withValues(alpha: 0.6)),
            const SizedBox(height: 12),
            const Text('No chats yet!\nTap "Hey!" on Browse to start chatting in 5 seconds.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: kHitMeUpOrange,
      onRefresh: _load,
      child: ListView.separated(
        itemCount: _convs.length,
        separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFEEEEEE)),
        itemBuilder: (_, i) {
          final c = _convs[i];
          final peerId = (c['user_a'] == myId ? c['user_b'] : c['user_a']).toString();
          final shortName = 'User ${peerId.substring(0, 6)}';
          return ListTile(
            leading: const CircleAvatar(
              backgroundColor: kHitMeUpOrange,
              child: Icon(Icons.sentiment_satisfied_alt, color: Colors.white),
            ),
            title: Text(shortName, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Tap to continue chatting'),
            trailing: const Icon(Icons.chevron_right, color: Colors.grey),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatScreen(
                  conversationId: c['id'] as String,
                  peerUserId: peerId,
                  peerName: shortName,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
