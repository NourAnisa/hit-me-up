import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart';
import '../services/ws_service.dart';
import 'chat_list_screen.dart';
import 'discover_screen.dart';
import 'games/games_hub_screen.dart';
import 'omi_hub_screen.dart';
import 'profile_screen.dart';
import 'voice_call_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  StreamSubscription<Map<String, dynamic>>? _wsSub;

  static const _pages = [
    DiscoverScreen(),
    ChatListScreen(),
    OmiHubScreen(embedded: true),
    GamesHubScreen(embedded: true),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _wsSub = wsService.events.listen((event) {
      if (event['type'] == 'call_offer' && mounted) {
        _showIncomingCallDialog(
          fromUserId: event['from_user_id'] as String,
          callerName: (event['caller_name']?.toString().isNotEmpty == true)
              ? event['caller_name'].toString()
              : 'Incoming Caller',
          sdp: event['sdp'] as String,
        );
      }
    });
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    super.dispose();
  }

  void _showIncomingCallDialog({
    required String fromUserId,
    required String callerName,
    required String sdp,
  }) {
    final myName =
        Supabase.instance.client.auth.currentUser?.userMetadata?['username']?.toString() ?? 'Me';
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.phone_in_talk, color: kHitMeUpOrange),
            const SizedBox(width: 8),
            Expanded(child: Text('$callerName is calling...')),
          ],
        ),
        content: const Text('Accept Otter Voice Call?'),
        actions: [
          TextButton(
            onPressed: () {
              wsService.send({'type': 'call_reject', 'peer_user_id': fromUserId});
              Navigator.pop(ctx);
            },
            child: const Text('Decline', style: TextStyle(color: Colors.red)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => VoiceCallScreen(
                    peerUserId: fromUserId,
                    peerName: callerName,
                    myName: myName,
                    isCaller: false,
                    incomingOfferSdp: sdp,
                  ),
                ),
              );
            },
            child: const Text('Accept'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kHitMeUpOrange,
        foregroundColor: Colors.white,
        titleSpacing: 14,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'chat',
                style: TextStyle(
                  color: kHitMeUpOrange,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Hit Me Up',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
            ),
          ],
        ),
      ),
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFFEAEAEA))),
        ),
        child: BottomNavigationBar(
          currentIndex: _index,
          onTap: (i) => setState(() => _index = i),
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: kHitMeUpOrange,
          unselectedItemColor: Colors.grey.shade600,
          selectedFontSize: 12,
          unselectedFontSize: 11,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.people_outline),
              activeIcon: Icon(Icons.people),
              label: 'Browse',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.chat_bubble_outline),
              activeIcon: Icon(Icons.chat_bubble),
              label: 'Chat',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.phone_in_talk_outlined),
              activeIcon: Icon(Icons.phone_in_talk),
              label: 'Telepath',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.sports_esports_outlined),
              activeIcon: Icon(Icons.sports_esports),
              label: 'Games',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: Icon(Icons.person),
              label: 'My Profile',
            ),
          ],
        ),
      ),
    );
  }
}
