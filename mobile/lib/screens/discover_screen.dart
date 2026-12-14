import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../main.dart';
import '../services/api_client.dart';
import '../services/ws_service.dart';
import 'chat_screen.dart';
import 'voice_call_screen.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  Map<String, dynamic>? _me;
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;
  bool _onlineOnly = false;
  String? _genderFilter;
  bool _telepathSearching = false;
  StreamSubscription<Map<String, dynamic>>? _telepathSub;
  final Set<String> _heySent = {};

  @override
  void initState() {
    super.initState();
    _load();
    _telepathSub = wsService.events.listen((event) {
      if (event['type'] == 'telepath_matched' && _telepathSearching && mounted) {
        setState(() => _telepathSearching = false);
        final myName = (_me?['display_name']?.toString().isNotEmpty == true)
            ? _me!['display_name'].toString()
            : (_me?['username']?.toString() ?? 'Me');
        if (event['should_initiate'] == true) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => VoiceCallScreen(
                peerUserId: event['peer_user_id'] as String,
                peerName: event['peer_name']?.toString() ?? 'Voice Match',
                myName: myName,
                isCaller: true,
              ),
            ),
          );
        }
      }
    });
  }

  @override
  void dispose() {
    if (_telepathSearching) {
      wsService.send({'type': 'telepath_leave'});
    }
    _telepathSub?.cancel();
    super.dispose();
  }

  void _toggleInlineTelepath() {
    if (_telepathSearching) {
      wsService.send({'type': 'telepath_leave'});
      setState(() => _telepathSearching = false);
    } else {
      final myName = (_me?['display_name']?.toString().isNotEmpty == true)
          ? _me!['display_name'].toString()
          : (_me?['username']?.toString() ?? 'Otter');
      wsService.send({'type': 'telepath_join', 'display_name': myName});
      setState(() => _telepathSearching = true);
    }
  }

  Future<void> _activateQuickBoost() async {
    try {
      await apiClient.activateBoost();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('🚀 Profilmu di-Boost ke paling atas selama 1 jam!')),
      );
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _showWhoHeyedSheet() async {
    try {
      final data = await apiClient.whoHeyedMe();
      if (!mounted) return;
      final admirers = (data['users'] as List?) ?? [];
      final isVip = data['is_vip'] == true;
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        builder: (ctx) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.55,
          maxChildSize: 0.85,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Yang Kirim ✋ Hey! (${admirers.length})',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                ],
              ),
              if (!isVip)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3E0),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Upgrade Otter VIP untuk membuka blur semua pengirim Hey! kepadamu.',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                ),
              if (admirers.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('Belum ada yang kirim Hey!. Coba pakai Boost!')),
                )
              else
                ...admirers.map((u) {
                  final map = Map<String, dynamic>.from(u as Map);
                  final blurred = map['blurred'] == true;
                  return ListTile(
                    leading: ClipOval(
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(
                          sigmaX: blurred ? 5 : 0,
                          sigmaY: blurred ? 5 : 0,
                        ),
                        child: const CircleAvatar(
                          backgroundColor: kHitMeUpNavy,
                          child: Icon(Icons.person, color: Colors.white),
                        ),
                      ),
                    ),
                    title: Text(map['display_name']?.toString() ?? 'Pengagum Rahasia'),
                    subtitle: Text('${map['country_code'] ?? ''} ${map['mbti'] ?? ''}'.trim()),
                    trailing: blurred
                        ? const Chip(
                            label: Text('VIP', style: TextStyle(color: Colors.white, fontSize: 11)),
                            backgroundColor: kHitMeUpOrange,
                          )
                        : TextButton(
                            onPressed: () async {
                              final conv = await apiClient.getOrCreateConversation(map['user_id'] as String);
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ChatScreen(
                                    conversationId: conv['id'] as String,
                                    peerUserId: map['user_id'] as String,
                                    peerName: map['display_name'].toString(),
                                  ),
                                ),
                              );
                            },
                            child: const Text('Chat'),
                          ),
                  );
                }),
            ],
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        apiClient.getMe(),
        apiClient.discoverUsers(gender: _genderFilter, onlineOnly: _onlineOnly),
      ]);
      if (mounted) {
        setState(() {
          _me = results[0] as Map<String, dynamic>;
          _users = results[1] as List<Map<String, dynamic>>;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editQuickStatus() async {
    final ctrl = TextEditingController(text: _me?['bio']?.toString() ?? '');
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Update Your Status'),
        content: TextField(
          controller: ctrl,
          maxLength: 80,
          decoration: const InputDecoration(
            hintText: 'Your Status here ;-)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kHitMeUpOrange),
            onPressed: () => Navigator.pop(context, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == null) return;
    final updated = await apiClient.updateMe({'bio': saved});
    if (mounted) setState(() => _me = updated);
  }

  Future<void> _tapHey(Map<String, dynamic> profile) async {
    final peerId = profile['id'] as String;
    final peerName = (profile['display_name']?.toString().isNotEmpty == true)
        ? profile['display_name'].toString()
        : profile['username'].toString();
    try {
      final conv = await apiClient.getOrCreateConversation(peerId);
      final convId = conv['id'] as String;
      // Iconic 1-tap "Hey!" ignition
      if (!_heySent.contains(peerId)) {
        await apiClient.sendMessage(convId, content: '✋ Hey!');
        if (mounted) setState(() => _heySent.add(peerId));
      }
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            conversationId: convId,
            peerUserId: peerId,
            peerName: peerName,
            peerAvatarUrl: profile['avatar_url']?.toString(),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  String _relativeTime(String? iso) {
    if (iso == null) return 'Just now';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return 'Just now';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 2) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min';
    if (diff.inHours < 24) return '${diff.inHours} hr';
    return '${diff.inDays}d';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: kHitMeUpOrange));
    }

    final myName = (_me?['display_name']?.toString().isNotEmpty == true)
        ? _me!['display_name'].toString()
        : (_me?['username']?.toString() ?? 'YOUR NAME');
    final myStatus = (_me?['bio']?.toString().isNotEmpty == true)
        ? _me!['bio'].toString()
        : 'Your Status here ;-)';

    return RefreshIndicator(
      color: kHitMeUpOrange,
      onRefresh: _load,
      child: ListView.separated(
        itemCount: _users.length + 2,
        separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFEEEEEE)),
        itemBuilder: (_, index) {
          if (index == 0) {
            // Unified Hit Me Up Quick Bar: Inline Telepath Voice Call + Boost + Filters right on Browse!
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _telepathSearching ? Colors.redAccent : kHitMeUpOrange,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: _toggleInlineTelepath,
                          icon: Icon(_telepathSearching ? Icons.graphic_eq : Icons.phone_in_talk, size: 18),
                          label: Text(
                            _telepathSearching ? 'Mencari Suara... (Batal)' : 'Telpon Acak (Telepath)',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: kHitMeUpOrange,
                          side: const BorderSide(color: kHitMeUpOrange),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: _activateQuickBoost,
                        icon: const Icon(Icons.rocket_launch, size: 17),
                        label: const Text('Boost', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'Siapa yang Kirim Hey!',
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFFFFF3E0),
                          foregroundColor: kHitMeUpOrange,
                        ),
                        onPressed: _showWhoHeyedSheet,
                        icon: const Icon(Icons.favorite, size: 20),
                      ),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('Online Now'),
                        selected: _onlineOnly,
                        selectedColor: const Color(0xFFFFD8C8),
                        onSelected: (v) {
                          setState(() => _onlineOnly = v);
                          _load();
                        },
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('All'),
                        selected: _genderFilter == null,
                        onSelected: (_) {
                          setState(() => _genderFilter = null);
                          _load();
                        },
                      ),
                      const SizedBox(width: 6),
                      ChoiceChip(
                        label: const Text('Female'),
                        selected: _genderFilter == 'female',
                        onSelected: (_) {
                          setState(() => _genderFilter = 'female');
                          _load();
                        },
                      ),
                      const SizedBox(width: 6),
                      ChoiceChip(
                        label: const Text('Male'),
                        selected: _genderFilter == 'male',
                        onSelected: (_) {
                          setState(() => _genderFilter = 'male');
                          _load();
                        },
                      ),
                    ],
                  ),
                ),
              ],
            );
          }

          if (index == 1) {
            // Pinned "YOUR NAME / Your Status here ;-)" card at top of Browse
            return Container(
              color: const Color(0xFFFFF5F0),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: kHitMeUpOrange,
                    backgroundImage: (_me?['avatar_url']?.toString().isNotEmpty == true)
                        ? NetworkImage(_me!['avatar_url'].toString())
                        : null,
                    child: (_me?['avatar_url']?.toString().isNotEmpty == true)
                        ? null
                        : Text(
                            myName.trim().isEmpty ? '?' : myName.trim()[0].toUpperCase(),
                            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          myName,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: _editQuickStatus,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFD8C8),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(myStatus, style: const TextStyle(fontSize: 14)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: _editQuickStatus,
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Column(
                        children: [
                          Icon(Icons.edit_note, size: 28, color: Colors.black54),
                          Text('Edit', style: TextStyle(fontSize: 11, color: Colors.black54)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          final item = _users[index - 2];
          final p = Map<String, dynamic>.from(item['profile'] as Map);
          final online = item['online'] == true;
          final peerId = p['id'] as String;
          final name = (p['display_name']?.toString().isNotEmpty == true)
              ? p['display_name'].toString()
              : p['username'].toString();
          final cc = (p['country_code']?.toString() ?? 'ID').trim();
          final gender = p['gender']?.toString() ?? 'unspecified';
          final mbti = (p['mbti']?.toString() ?? '').trim();
          final bio = (p['bio']?.toString().isNotEmpty == true)
              ? p['bio'].toString()
              : 'Hey! Let\'s chat :)';
          final sent = _heySent.contains(peerId);
          final ringColor = gender == 'female'
              ? Colors.pinkAccent
              : gender == 'male'
                  ? Colors.blueAccent
                  : (online ? kHitMeUpOrange : Colors.blueGrey.shade200);

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Stack(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: ringColor,
                          width: 2.2,
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 24,
                        backgroundColor: kHitMeUpNavy,
                        backgroundImage: (p['avatar_url']?.toString().isNotEmpty == true)
                            ? NetworkImage(p['avatar_url'].toString())
                            : null,
                        child: (p['avatar_url']?.toString().isNotEmpty == true)
                            ? null
                            : Text(
                                name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
                                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                    if (online)
                      Positioned(
                        right: 1,
                        bottom: 1,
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
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (index <= 2)
                            Container(
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: Colors.red.shade700,
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: const Text(
                                'NEW',
                                style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ),
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    '$name ($cc)',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                                  ),
                                ),
                                if (mbti.isNotEmpty)
                                  Container(
                                    margin: const EdgeInsets.only(left: 5),
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: kHitMeUpNavy.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      mbti,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: kHitMeUpNavy,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            online ? 'Just now' : _relativeTime(p['last_seen_at']?.toString()),
                            style: const TextStyle(
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F2F2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(bio, style: const TextStyle(fontSize: 13.5, color: Colors.black87)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                if (online)
                  IconButton(
                    tooltip: 'Telpon $name',
                    icon: const Icon(Icons.call, color: kHitMeUpOrange, size: 22),
                    onPressed: () {
                      final myName = (_me?['display_name']?.toString().isNotEmpty == true)
                          ? _me!['display_name'].toString()
                          : (_me?['username']?.toString() ?? 'Me');
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => VoiceCallScreen(
                            peerUserId: peerId,
                            peerName: name,
                            myName: myName,
                            isCaller: true,
                          ),
                        ),
                      );
                    },
                  ),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _tapHey(p),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.back_hand_outlined,
                          size: 28,
                          color: sent ? kHitMeUpOrange : Colors.grey.shade600,
                        ),
                        Text(
                          'Hey!',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: sent ? kHitMeUpOrange : Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
