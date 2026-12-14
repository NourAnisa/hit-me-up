import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/api_client.dart';
import '../services/ws_service.dart';

class ChatScreen extends StatefulWidget {
  final String conversationId;
  final String peerUserId;
  final String peerName;

  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.peerUserId,
    required this.peerName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final List<Map<String, dynamic>> _messages = [];
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  bool _peerTyping = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _loadMessages();
    _wsSub = wsService.events.listen((event) {
      if (event['type'] == 'new_message') {
        final msg = Map<String, dynamic>.from(event['message'] as Map);
        if (msg['conversation_id'] == widget.conversationId && mounted) {
          setState(() => _messages.insert(0, msg));
        }
      } else if (event['type'] == 'typing' &&
          event['conversation_id'] == widget.conversationId &&
          mounted) {
        setState(() => _peerTyping = event['is_typing'] == true);
      }
    });
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _loadMessages() async {
    try {
      final list = await apiClient.listMessages(widget.conversationId);
      if (mounted) {
        setState(() {
          _messages
            ..clear()
            ..addAll(list);
        });
      }
    } catch (_) {}
  }

  Future<void> _sendText() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    _input.clear();
    try {
      final msg = await apiClient.sendMessage(widget.conversationId, content: text);
      if (mounted) setState(() => _messages.insert(0, msg));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sendImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 75, maxWidth: 1280);
    if (picked == null) return;
    setState(() => _sending = true);
    try {
      final bytes = await picked.readAsBytes();
      final uid = Supabase.instance.client.auth.currentUser!.id;
      final path = '$uid/${DateTime.now().millisecondsSinceEpoch}.jpg';
      await Supabase.instance.client.storage.from('chat-images').uploadBinary(path, bytes);
      final signedUrl = await Supabase.instance.client.storage.from('chat-images').createSignedUrl(path, 86400 * 7);
      final msg = await apiClient.sendMessage(
        widget.conversationId,
        messageType: 'image',
        imageUrl: signedUrl,
      );
      if (mounted) setState(() => _messages.insert(0, msg));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal kirim gambar: $e')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _blockPeer() async {
    await apiClient.blockUser(widget.peerUserId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pengguna diblokir.')));
    Navigator.pop(context);
  }

  Future<void> _reportPeer() async {
    await apiClient.reportUser(
      reportedUserId: widget.peerUserId,
      reason: 'harassment',
      details: 'Reported from chat screen',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Laporan dikirim ke moderasi.')));
  }

  @override
  Widget build(BuildContext context) {
    final myId = Supabase.instance.client.auth.currentUser?.id ?? '';
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.peerName, style: const TextStyle(fontSize: 16)),
            if (_peerTyping)
              const Text('sedang mengetik...', style: TextStyle(fontSize: 12, color: Color(0xFFFF6B00))),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'block') _blockPeer();
              if (v == 'report') _reportPeer();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'report', child: Text('Laporkan Pengguna')),
              PopupMenuItem(value: 'block', child: Text('Blokir Pengguna')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              reverse: true,
              padding: const EdgeInsets.all(12),
              itemCount: _messages.length,
              itemBuilder: (_, i) {
                final m = _messages[i];
                final isMe = m['sender_id'] == myId;
                return Align(
                  alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.all(10),
                    constraints: const BoxConstraints(maxWidth: 280),
                    decoration: BoxDecoration(
                      color: isMe
                          ? Theme.of(context).colorScheme.primaryContainer
                          : Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: m['message_type'] == 'image' && m['image_url'] != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(m['image_url'] as String, fit: BoxFit.cover),
                          )
                        : Text(m['content']?.toString() ?? ''),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: Row(
                children: [
                  IconButton(onPressed: _sending ? null : _sendImage, icon: const Icon(Icons.image_outlined)),
                  Expanded(
                    child: TextField(
                      controller: _input,
                      decoration: const InputDecoration(
                        hintText: 'Tulis pesan...',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (v) {
                        wsService.send({
                          'type': 'typing',
                          'conversation_id': widget.conversationId,
                          'peer_user_id': widget.peerUserId,
                          'is_typing': v.isNotEmpty,
                        });
                      },
                      onSubmitted: (_) => _sendText(),
                    ),
                  ),
                  IconButton(onPressed: _sending ? null : _sendText, icon: const Icon(Icons.send)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
