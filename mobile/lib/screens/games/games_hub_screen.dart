import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import 'catch_otter_game.dart';
import 'find_me_game.dart';
import 'gun_strike_game.dart';

class GamesHubScreen extends StatefulWidget {
  final bool embedded;
  const GamesHubScreen({super.key, this.embedded = false});

  @override
  State<GamesHubScreen> createState() => _GamesHubScreenState();
}

class _GamesHubScreenState extends State<GamesHubScreen> {
  String _selectedBoard = 'catch_otter';
  List<Map<String, dynamic>> _leaders = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadLeaderboard();
  }

  Future<void> _loadLeaderboard() async {
    setState(() => _loading = true);
    try {
      final list = await apiClient.leaderboard(_selectedBoard);
      if (mounted) setState(() => _leaders = list);
    } catch (_) {
      if (mounted) setState(() => _leaders = []);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = ListView(
      padding: const EdgeInsets.all(16),
        children: [
          _GameCard(
            title: 'Catch Otter',
            subtitle: 'Tangkap otter secepat mungkin dalam 20 detik!',
            icon: Icons.pets,
            color: const Color(0xFF002B6B),
            onPlay: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const CatchOtterGame()));
              _loadLeaderboard();
            },
          ),
          const SizedBox(height: 10),
          _GameCard(
            title: 'Gun Strike',
            subtitle: 'Uji refleks! Tembak tepat saat sinyal FIRE muncul.',
            icon: Icons.gps_fixed,
            color: const Color(0xFFFF6B00),
            onPlay: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const GunStrikeGame()));
              _loadLeaderboard();
            },
          ),
          const SizedBox(height: 10),
          _GameCard(
            title: 'Find Me',
            subtitle: 'Temukan ikon yang berbeda di antara grid dalam 15 detik.',
            icon: Icons.search,
            color: Colors.indigo,
            onPlay: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const FindMeGame()));
              _loadLeaderboard();
            },
          ),
          const Divider(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Leaderboard', style: Theme.of(context).textTheme.titleMedium),
              DropdownButton<String>(
                value: _selectedBoard,
                items: const [
                  DropdownMenuItem(value: 'catch_otter', child: Text('Catch Otter')),
                  DropdownMenuItem(value: 'gun_strike', child: Text('Gun Strike')),
                  DropdownMenuItem(value: 'find_me', child: Text('Find Me')),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _selectedBoard = v);
                  _loadLeaderboard();
                },
              ),
            ],
          ),
          if (_loading)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
          else if (_leaders.isEmpty)
            const Padding(padding: EdgeInsets.all(16), child: Text('Belum ada skor. Jadilah yang pertama!'))
          else
            ..._leaders.asMap().entries.map((e) {
              final rank = e.key + 1;
              final row = e.value;
              return ListTile(
                leading: CircleAvatar(child: Text('#$rank')),
                title: Text(row['display_name']?.toString().isNotEmpty == true
                    ? row['display_name'].toString()
                    : row['username'].toString()),
                subtitle: Text(row['country_code']?.toString() ?? ''),
                trailing: Text('${row['best_score']} pts', style: const TextStyle(fontWeight: FontWeight.bold)),
              );
            }),
      ],
    );

    if (widget.embedded) return content;
    return Scaffold(
      appBar: AppBar(title: const Text('Otter Mini-Games')),
      body: content,
    );
  }
}

class _GameCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onPlay;

  const _GameCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(backgroundColor: color.withValues(alpha: 0.15), child: Icon(icon, color: color)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: FilledButton(onPressed: onPlay, child: const Text('Main')),
      ),
    );
  }
}
