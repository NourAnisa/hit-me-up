import 'package:flutter/material.dart';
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

  String _preview(Map<String, dynamic> c) {
    final type = c['last_message_type']?.toString() ?? 'text';
    final msg = c['last_message']?.toString() ?? '';
    if (type == 'image') return '📷 Temporary Photo (3s)';
    if (type == 'voice') return '🎤 Voice Note';
    return msg.isEmpty ? 'Tap to start chatting' : msg;
  }

  @override
  Widget build(BuildContext context) {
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
            const Text(
              'Belum ada chat!\nKetuk "Hey!" di tab Browse untuk mulai ngobrol dalam 5 detik.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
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
          final peerId = c['peer_user_id']?.toString() ?? '';
          final peerName = c['peer_name']?.toString() ?? 'User';
          final avatarUrl = c['peer_avatar_url']?.toString();
          final country = c['peer_country']?.toString() ?? '';
          final online = c['peer_online'] == true;
          final unread = (c['unread_count'] as num?)?.toInt() ?? 0;

          return ListTile(
            leading: Stack(
              children: [
                CircleAvatar(
                  radius: 23,
                  backgroundColor: kHitMeUpNavy,
                  backgroundImage: (avatarUrl != null && avatarUrl.isNotEmpty)
                      ? NetworkImage(avatarUrl)
                      : null,
                  child: (avatarUrl != null && avatarUrl.isNotEmpty)
                      ? null
                      : Text(
                          peerName.trim().isEmpty ? '?' : peerName.trim()[0].toUpperCase(),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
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
            title: Text(
              country.isNotEmpty ? '$peerName ($country)' : peerName,
              style: TextStyle(
                fontWeight: unread > 0 ? FontWeight.bold : FontWeight.w600,
              ),
            ),
            subtitle: Text(
              _preview(c),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: unread > 0 ? Colors.black87 : Colors.grey.shade600,
                fontWeight: unread > 0 ? FontWeight.w500 : FontWeight.normal,
              ),
            ),
            trailing: unread > 0
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: kHitMeUpOrange,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$unread',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  )
                : const Icon(Icons.chevron_right, color: Colors.grey),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChatScreen(
                    conversationId: c['id'] as String,
                    peerUserId: peerId,
                    peerName: peerName,
                    peerAvatarUrl: avatarUrl,
                  ),
                ),
              );
              _load();
            },
          );
        },
      ),
    );
  }
}
