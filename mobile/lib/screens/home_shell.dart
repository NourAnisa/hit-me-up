import 'package:flutter/material.dart';
import '../main.dart';
import 'chat_list_screen.dart';
import 'discover_screen.dart';
import 'games/games_hub_screen.dart';
import 'profile_screen.dart';

class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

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
