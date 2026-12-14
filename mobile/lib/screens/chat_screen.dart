import 'dart:async';
import 'dart:ui';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart';
import '../services/api_client.dart';
import '../services/ws_service.dart';
import 'games/games_hub_screen.dart';
import 'voice_call_screen.dart';

class ChatScreen extends StatefulWidget {
  final String conversationId;
  final String peerUserId;
  final String peerName;
  final String? peerAvatarUrl;

  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.peerUserId,
    required this.peerName,
    this.peerAvatarUrl,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _audioPlayer = AudioPlayer();
  final List<Map<String, dynamic>> _messages = [];
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  String? _playingUrl;
  bool _peerTyping = false;
  bool _sending = false;
  bool _showRelationship = false;

  int get _relationshipLevel => (_messages.length ~/ 5) + 1;
  bool get _photoUnlocked => _relationshipLevel >= 3;
  int get _letterLimit => 35 + (_relationshipLevel * 10);

  @override
  void initState() {
    super.initState();
    _loadMessages();
    apiClient.markConversationRead(widget.conversationId);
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
    _audioPlayer.dispose();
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

  Future<void> _sendTempPhoto() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 75, maxWidth: 1280);
    if (picked == null) return;
    setState(() => _sending = true);
    try {
      final bytes = await picked.readAsBytes();
      final uid = Supabase.instance.client.auth.currentUser!.id;
      final path = '$uid/${DateTime.now().millisecondsSinceEpoch}.jpg';
      await Supabase.instance.client.storage.from('chat-images').uploadBinary(path, bytes);
      final signedUrl = await Supabase.instance.client.storage.from('chat-images').createSignedUrl(path, 86400);
      final msg = await apiClient.sendMessage(
        widget.conversationId,
        messageType: 'image',
        content: 'Temporary Photo (3s)',
        imageUrl: signedUrl,
      );
      if (mounted) setState(() => _messages.insert(0, msg));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal kirim foto: $e')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sendVoiceNote() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.audio, withData: true);
    if (res == null || res.files.isEmpty) return;
    final file = res.files.first;
    final bytes = file.bytes;
    if (bytes == null) return;
    setState(() => _sending = true);
    try {
      final uid = Supabase.instance.client.auth.currentUser!.id;
      final ext = (file.extension ?? 'm4a').toLowerCase();
      final path = '$uid/vn_${DateTime.now().millisecondsSinceEpoch}.$ext';
      await Supabase.instance.client.storage.from('voice-notes').uploadBinary(path, bytes);
      final publicUrl = Supabase.instance.client.storage.from('voice-notes').getPublicUrl(path);
      final msg = await apiClient.sendMessage(
        widget.conversationId,
        messageType: 'voice',
        content: '🎤 Voice Note',
        imageUrl: publicUrl,
      );
      if (mounted) setState(() => _messages.insert(0, msg));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal kirim voice note: $e')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _togglePlayVoice(String url) async {
    if (_playingUrl == url) {
      await _audioPlayer.stop();
      setState(() => _playingUrl = null);
    } else {
      await _audioPlayer.play(UrlSource(url));
      setState(() => _playingUrl = url);
      _audioPlayer.onPlayerComplete.listen((_) {
        if (mounted) setState(() => _playingUrl = null);
      });
    }
  }

  void _openPlusMenu() {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera, color: kHitMeUpOrange),
              title: const Text('Send Temporary Photo (3 sec)'),
              onTap: () {
                Navigator.pop(context);
                _sendTempPhoto();
              },
            ),
            ListTile(
              leading: const Icon(Icons.mic, color: kHitMeUpOrange),
              title: const Text('Send Voice Note (Audio)'),
              onTap: () {
                Navigator.pop(context);
                _sendVoiceNote();
              },
            ),
            ListTile(
              leading: const Icon(Icons.sports_esports, color: kHitMeUpNavy),
              title: const Text('Play Otter Mini-Game'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const GamesHubScreen()));
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _blockPeer() async {
    await apiClient.blockUser(widget.peerUserId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User blocked.')));
    Navigator.pop(context);
  }

  Future<void> _reportPeer() async {
    await apiClient.reportUser(
      reportedUserId: widget.peerUserId,
      reason: 'harassment',
      details: 'Reported from chat screen',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report submitted.')));
  }

  String _relativeTime(String? iso) {
    if (iso == null) return 'just now';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return 'just now';
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return '${diff.inSeconds.clamp(1, 59)} sec';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min';
    return '${diff.inHours} hr';
  }

  @override
  Widget build(BuildContext context) {
    final myId = Supabase.instance.client.auth.currentUser?.id ?? '';
    final remaining = (_letterLimit - _input.text.length).clamp(0, _letterLimit);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: kHitMeUpOrange,
        foregroundColor: Colors.white,
        titleSpacing: 0,
        title: InkWell(
          onTap: () => setState(() => _showRelationship = !_showRelationship),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: const Text('chat',
                    style: TextStyle(color: kHitMeUpOrange, fontSize: 11, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Chat - ${widget.peerName}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(_showRelationship ? Icons.arrow_drop_up : Icons.arrow_drop_down, size: 18),
                      ],
                    ),
                    if (_peerTyping)
                      const Text('typing...', style: TextStyle(fontSize: 11, color: Colors.white70)),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Voice Call',
            icon: const Icon(Icons.call),
            onPressed: () {
              final myName = Supabase.instance.client.auth.currentUser
                      ?.userMetadata?['username']
                      ?.toString() ??
                  'Me';
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => VoiceCallScreen(
                    peerUserId: widget.peerUserId,
                    peerName: widget.peerName,
                    myName: myName,
                    isCaller: true,
                  ),
                ),
              );
            },
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'block') _blockPeer();
              if (v == 'report') _reportPeer();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'report', child: Text('Report User')),
              PopupMenuItem(value: 'block', child: Text('Block User')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (_showRelationship)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: Color(0xFFEEEEEE))),
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))],
              ),
              child: Column(
                children: [
                  Text(
                    'Relationship : Lv.$_relationshipLevel',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: kHitMeUpOrange),
                  ),
                  const SizedBox(height: 8),
                  Text('Letters limit send : $_letterLimit letters', style: const TextStyle(fontSize: 14)),
                  Text('Messages history : ${20 + _relationshipLevel * 10} messages', style: const TextStyle(fontSize: 14)),
                  const SizedBox(height: 4),
                  Text(
                    _photoUnlocked
                        ? '✨ Blind Photo Unlocked! (Lv.3+)'
                        : '🔒 Foto profil lawan bicara terbuka jelas di Lv.3',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _photoUnlocked ? Colors.green.shade700 : kHitMeUpNavy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Up to the next level : ${5 - (_messages.length % 5)} conv.',
                    style: const TextStyle(fontSize: 13, color: Colors.grey),
                  ),
                ],
              ),
            ),
          Expanded(
            child: ListView.builder(
              reverse: true,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              itemCount: _messages.length,
              itemBuilder: (_, i) {
                final m = _messages[i];
                final isMe = m['sender_id'] == myId;
                final content = m['content']?.toString() ?? '';
                final isHey = content.contains('Hey!') && content.length <= 10;
                final isImage = m['message_type'] == 'image' && m['image_url'] != null;
                final isVoice = m['message_type'] == 'voice' && m['image_url'] != null;

                final bubble = Container(
                  padding: EdgeInsets.symmetric(horizontal: isHey ? 18 : 14, vertical: isHey ? 10 : 9),
                  constraints: const BoxConstraints(maxWidth: 260),
                  decoration: BoxDecoration(
                    color: isMe ? kHitMeUpOrange : const Color(0xFFEBEBEB),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: isImage
                      ? InkWell(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => _TempPhotoViewer(imageUrl: m['image_url'] as String),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.timer, size: 18, color: isMe ? Colors.white : kHitMeUpOrange),
                              const SizedBox(width: 6),
                              Text(
                                'Tap to view photo (3s)',
                                style: TextStyle(
                                  color: isMe ? Colors.white : Colors.black87,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        )
                      : isVoice
                          ? InkWell(
                              onTap: () => _togglePlayVoice(m['image_url'] as String),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _playingUrl == m['image_url'] ? Icons.stop_circle : Icons.play_circle_fill,
                                    size: 24,
                                    color: isMe ? Colors.white : kHitMeUpOrange,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _playingUrl == m['image_url'] ? 'Playing voice...' : 'Voice Note',
                                    style: TextStyle(
                                      color: isMe ? Colors.white : Colors.black87,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Text(
                              content,
                              style: TextStyle(
                                color: isMe ? Colors.white : Colors.black87,
                                fontSize: isHey ? 24 : 15,
                                fontWeight: isHey ? FontWeight.w800 : FontWeight.normal,
                              ),
                            ),
                );

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!isMe) ...[
                        ClipOval(
                          child: ImageFiltered(
                            imageFilter: ImageFilter.blur(
                              sigmaX: _photoUnlocked ? 0 : 4.5,
                              sigmaY: _photoUnlocked ? 0 : 4.5,
                            ),
                            child: CircleAvatar(
                              radius: 16,
                              backgroundColor: kHitMeUpOrange,
                              backgroundImage: (widget.peerAvatarUrl != null && widget.peerAvatarUrl!.isNotEmpty)
                                  ? NetworkImage(widget.peerAvatarUrl!)
                                  : null,
                              child: (widget.peerAvatarUrl != null && widget.peerAvatarUrl!.isNotEmpty)
                                  ? null
                                  : const Icon(Icons.sentiment_satisfied_alt, size: 18, color: Colors.white),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Column(
                        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                        children: [
                          bubble,
                          const SizedBox(height: 3),
                          Text(
                            _relativeTime(m['created_at']?.toString()),
                            style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.grey),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
              decoration: const BoxDecoration(
                color: Color(0xFFF8F8F8),
                border: Border(top: BorderSide(color: Color(0xFFE5E5E5))),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 36,
                    height: 36,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kHitMeUpOrange,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                      onPressed: _sending ? null : _openPlusMenu,
                      child: const Icon(Icons.add, size: 22),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _input,
                      maxLength: _letterLimit,
                      decoration: InputDecoration(
                        hintText: 'Type a message :)',
                        counterText: '',
                        suffixText: '$remaining',
                        suffixStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: const BorderSide(color: Color(0xFFDDDDDD)),
                        ),
                      ),
                      onChanged: (v) {
                        setState(() {});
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
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: _sending ? null : _sendText,
                    child: const Text(
                      'Send',
                      style: TextStyle(color: kHitMeUpOrange, fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Iconic Hit Me Up Temporary Photo Viewer (3-second countdown)
class _TempPhotoViewer extends StatefulWidget {
  final String imageUrl;
  const _TempPhotoViewer({required this.imageUrl});

  @override
  State<_TempPhotoViewer> createState() => _TempPhotoViewerState();
}

class _TempPhotoViewerState extends State<_TempPhotoViewer> {
  int _sec = 3;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_sec <= 1) {
        t.cancel();
        if (mounted) Navigator.pop(context);
      } else {
        setState(() => _sec--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Center(child: Image.network(widget.imageUrl, fit: BoxFit.contain)),
            Positioned(
              top: 16,
              right: 20,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$_sec',
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
