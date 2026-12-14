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
  StreamSubscription<Map<String, dynamic>>? _wsSub;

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
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: kHitMeUpOrange,
          foregroundColor: Colors.white,
          titleSpacing: 12,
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
          actions: [
            IconButton(
              tooltip: 'Telepath, Quiz & Who Hey!',
              icon: const Icon(Icons.bolt, size: 26),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const OmiHubScreen()),
              ),
            ),
            IconButton(
              tooltip: 'Otter Mini-Games',
              icon: const Icon(Icons.star_border, size: 26),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const GamesHubScreen()),
              ),
            ),
          ],
          bottom: const TabBar(
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            labelColor: Colors.white,
            unselectedLabelColor: Color(0xCCFFFFFF),
            labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            tabs: [
              Tab(text: 'Browse'),
              Tab(text: 'Chat'),
              Tab(text: 'My Profile'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            DiscoverScreen(),
            ChatListScreen(),
            ProfileScreen(),
          ],
        ),
      ),
    );
  }
}
