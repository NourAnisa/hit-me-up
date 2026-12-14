import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart';
import '../services/api_client.dart';
import '../services/ws_service.dart';
import 'chat_screen.dart';
import 'voice_call_screen.dart';

/// Omi-inspired Hub: Telepath (Random Blind Voice Match), See Who Sent Hey!, Turbo Boost & Daily Love-Style Quiz
class OmiHubScreen extends StatefulWidget {
  final bool embedded;
  const OmiHubScreen({super.key, this.embedded = false});

  @override
  State<OmiHubScreen> createState() => _OmiHubScreenState();
}

class _OmiHubScreenState extends State<OmiHubScreen> {
  bool _searchingTelepath = false;
  StreamSubscription<Map<String, dynamic>>? _wsSub;

  Map<String, dynamic>? _whoHeyed;
  Map<String, dynamic>? _quiz;
  final Map<String, int> _selectedAnswers = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
    _wsSub = wsService.events.listen((event) {
      if (event['type'] == 'telepath_matched' && mounted) {
        setState(() => _searchingTelepath = false);
        final myName =
            Supabase.instance.client.auth.currentUser?.userMetadata?['username']?.toString() ?? 'Me';
        final shouldInitiate = event['should_initiate'] == true;
        if (shouldInitiate) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => VoiceCallScreen(
                peerUserId: event['peer_user_id'] as String,
                peerName: event['peer_name']?.toString() ?? 'Telepath Match',
                myName: myName,
                isCaller: true,
              ),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Telepath matched! Connecting voice call...')),
          );
        }
      }
    });
  }

  @override
  void dispose() {
    if (_searchingTelepath) {
      wsService.send({'type': 'telepath_leave'});
    }
    _wsSub?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        apiClient.whoHeyedMe(),
        apiClient.getDailyQuiz(),
      ]);
      if (mounted) {
        setState(() {
          _whoHeyed = res[0];
          _quiz = res[1];
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toggleTelepath() {
    if (_searchingTelepath) {
      wsService.send({'type': 'telepath_leave'});
      setState(() => _searchingTelepath = false);
    } else {
      final myName =
          Supabase.instance.client.auth.currentUser?.userMetadata?['username']?.toString() ?? 'Otter';
      wsService.send({'type': 'telepath_join', 'display_name': myName});
      setState(() => _searchingTelepath = true);
    }
  }

  Future<void> _boostProfile() async {
    try {
      await apiClient.activateBoost();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('🚀 Turbo Boost aktif! Profilmu tampil paling atas selama 1 jam.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _submitQuiz() async {
    final questions = (_quiz?['questions'] as List?) ?? [];
    if (_selectedAnswers.length < questions.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Jawab semua 3 pertanyaan dulu ya!')),
      );
      return;
    }
    final payload = _selectedAnswers.entries
        .map((e) => {'question_id': e.key, 'answer_index': e.value})
        .toList();
    final res = await apiClient.submitDailyQuiz(payload);
    if (!mounted) return;
    setState(() => _quiz?['love_style'] = res['love_style']);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('✨ Love Style kamu: ${res['love_style']}!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final admirers = (_whoHeyed?['users'] as List?) ?? [];
    final isVip = _whoHeyed?['is_vip'] == true;
    final questions = (_quiz?['questions'] as List?) ?? [];
    final loveStyle = _quiz?['love_style']?.toString() ?? '';

    final tabBar = const TabBar(
      indicatorColor: kHitMeUpOrange,
      labelColor: kHitMeUpNavy,
      unselectedLabelColor: Colors.grey,
      tabs: [
        Tab(icon: Icon(Icons.phone_in_talk, size: 20), text: 'Telepath'),
        Tab(icon: Icon(Icons.favorite, size: 20), text: 'Who Hey!'),
        Tab(icon: Icon(Icons.psychology, size: 20), text: 'Quiz'),
      ],
    );

    final body = _loading
        ? const Center(child: CircularProgressIndicator(color: kHitMeUpOrange))
        : TabBarView(
                children: [
                  // 1. OMI TELEPATH (Random Blind Voice Match + Turbo Boost)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 130,
                          height: 130,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _searchingTelepath
                                ? kHitMeUpOrange.withValues(alpha: 0.2)
                                : kHitMeUpNavy.withValues(alpha: 0.1),
                            border: Border.all(
                              color: _searchingTelepath ? kHitMeUpOrange : kHitMeUpNavy,
                              width: 3,
                            ),
                          ),
                          child: Icon(
                            _searchingTelepath ? Icons.graphic_eq : Icons.headset_mic,
                            size: 62,
                            color: _searchingTelepath ? kHitMeUpOrange : kHitMeUpNavy,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          _searchingTelepath ? 'Mencari teman suara...' : 'Telepath Blind Voice Call',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Ngobrol suara langsung secara acak dengan pengguna online — gratis P2P WebRTC!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.black54),
                        ),
                        const SizedBox(height: 28),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: _searchingTelepath ? Colors.redAccent : kHitMeUpOrange,
                            ),
                            onPressed: _toggleTelepath,
                            child: Text(
                              _searchingTelepath ? 'Batalkan Pencarian' : 'Mulai Telepath Sekarang',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: OutlinedButton.icon(
                            onPressed: _boostProfile,
                            icon: const Icon(Icons.rocket_launch, color: kHitMeUpOrange),
                            label: const Text('Turbo Boost Profil (1 Jam di Paling Atas)'),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 2. OMI "SEE WHO SENT HEY!" (Blurred for Free, Unlocked for VIP)
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF3E0),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: kHitMeUpOrange.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.workspace_premium, color: kHitMeUpOrange, size: 32),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                isVip
                                    ? 'Otter VIP Aktif — semua pengirim Hey! terbuka.'
                                    : '${admirers.length} orang mengirim ✋ Hey! kepadamu. Upgrade Otter VIP untuk membuka blur!',
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (admirers.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: Text('Belum ada yang mengirim Hey!. Aktifkan Turbo Boost!')),
                        )
                      else
                        ...admirers.map((u) {
                          final map = Map<String, dynamic>.from(u as Map);
                          final blurred = map['blurred'] == true;
                          return Card(
                            child: ListTile(
                              leading: ImageFiltered(
                                imageFilter: ImageFilter.blur(
                                  sigmaX: blurred ? 5 : 0,
                                  sigmaY: blurred ? 5 : 0,
                                ),
                                child: const CircleAvatar(
                                  backgroundColor: kHitMeUpNavy,
                                  child: Icon(Icons.person, color: Colors.white),
                                ),
                              ),
                              title: Text(map['display_name']?.toString() ?? 'Secret Admirer'),
                              subtitle: Text(
                                '${map['country_code'] ?? ''} ${map['mbti'] ?? ''}'.trim(),
                              ),
                              trailing: blurred
                                  ? const Chip(
                                      label: Text('VIP', style: TextStyle(color: Colors.white, fontSize: 11)),
                                      backgroundColor: kHitMeUpOrange,
                                    )
                                  : TextButton(
                                      onPressed: () async {
                                        final conv = await apiClient
                                            .getOrCreateConversation(map['user_id'] as String);
                                        if (!context.mounted) return;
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
                            ),
                          );
                        }),
                    ],
                  ),

                  // 3. OMI DAILY LOVE-STYLE QUIZ
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (loveStyle.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: kHitMeUpNavy,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '✨ Love Style Kamu: $loveStyle',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ...questions.map((raw) {
                        final q = Map<String, dynamic>.from(raw as Map);
                        final qid = q['id'] as String;
                        final opts = List<String>.from(q['options'] as List);
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  q['question'].toString(),
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                ),
                                const SizedBox(height: 8),
                                ...opts.asMap().entries.map((e) {
                                  final selected = _selectedAnswers[qid] == e.key;
                                  return ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(
                                      selected ? Icons.radio_button_checked : Icons.radio_button_off,
                                      color: selected ? kHitMeUpOrange : Colors.grey,
                                    ),
                                    title: Text(e.value),
                                    onTap: () => setState(() => _selectedAnswers[qid] = e.key),
                                  );
                                }),
                              ],
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: kHitMeUpOrange),
                        onPressed: _submitQuiz,
                        child: const Text('Lihat Hasil Love Style Saya'),
                      ),
                    ],
                  ),
                ],
              );

    if (widget.embedded) {
      return DefaultTabController(
        length: 3,
        child: Column(
          children: [
            Material(color: Colors.white, child: tabBar),
            Expanded(child: body),
          ],
        ),
      );
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: kHitMeUpOrange,
          foregroundColor: Colors.white,
          title: const Text('Telepath & Match'),
        ),
        body: Column(
          children: [
            Material(color: Colors.white, child: tabBar),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
