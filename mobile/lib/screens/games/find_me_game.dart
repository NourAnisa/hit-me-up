import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../widgets/game_sprites.dart';

class FindMeGame extends StatefulWidget {
  const FindMeGame({super.key});

  @override
  State<FindMeGame> createState() => _FindMeGameState();
}

class _FindMeGameState extends State<FindMeGame> {
  final _rng = Random();
  int _oddIndex = 0;
  int _score = 0;
  int _secondsLeft = 15;
  bool _running = false;
  Timer? _clock;

  void _start() {
    _clock?.cancel();
    setState(() {
      _score = 0;
      _secondsLeft = 15;
      _running = true;
      _oddIndex = _rng.nextInt(16);
    });
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_secondsLeft <= 1) {
        _finish();
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  Future<void> _finish() async {
    _clock?.cancel();
    setState(() => _running = false);
    try {
      await apiClient.submitScore(gameType: 'find_me', score: _score, durationMs: 15000);
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Selesai! Skor Find Me: $_score')));
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Find Me')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Text('Skor: $_score', style: Theme.of(context).textTheme.titleLarge),
                Text('Waktu: ${_secondsLeft}s', style: Theme.of(context).textTheme.titleLarge),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: GridView.builder(
                itemCount: 16,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemBuilder: (_, i) {
                  final isOdd = i == _oddIndex;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      if (!_running) return;
                      setState(() {
                        if (isOdd) {
                          _score += 15;
                          _oddIndex = _rng.nextInt(16);
                        } else {
                          _score = max(0, _score - 5);
                        }
                      });
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.indigo.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: isOdd ? const BearSprite(size: 52) : const OtterSprite(size: 52),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (!_running)
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: _start, child: const Text('Mulai Main')),
              ),
          ],
        ),
      ),
    );
  }
}
