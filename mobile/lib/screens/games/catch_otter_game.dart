import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../widgets/game_sprites.dart';

class CatchOtterGame extends StatefulWidget {
  const CatchOtterGame({super.key});

  @override
  State<CatchOtterGame> createState() => _CatchOtterGameState();
}

class _CatchOtterGameState extends State<CatchOtterGame> {
  final _rng = Random();
  int _activeIndex = -1;
  int _score = 0;
  int _secondsLeft = 20;
  bool _running = false;
  Timer? _clock;
  Timer? _spawner;

  void _start() {
    _clock?.cancel();
    _spawner?.cancel();
    setState(() {
      _score = 0;
      _secondsLeft = 20;
      _running = true;
      _activeIndex = _rng.nextInt(9);
    });
    _clock = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_secondsLeft <= 1) {
        _finish();
      } else {
        setState(() => _secondsLeft--);
      }
    });
    _spawner = Timer.periodic(const Duration(milliseconds: 650), (_) {
      if (_running) setState(() => _activeIndex = _rng.nextInt(9));
    });
  }

  Future<void> _finish() async {
    _clock?.cancel();
    _spawner?.cancel();
    setState(() {
      _running = false;
      _activeIndex = -1;
    });
    try {
      await apiClient.submitScore(gameType: 'catch_otter', score: _score, durationMs: 20000);
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Selesai! Skor Catch Otter kamu: $_score')));
  }

  @override
  void dispose() {
    _clock?.cancel();
    _spawner?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Catch Otter')),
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
            const SizedBox(height: 24),
            Expanded(
              child: GridView.builder(
                itemCount: 9,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                ),
                itemBuilder: (_, i) {
                  final hasOtter = i == _activeIndex;
                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      if (!_running) return;
                      setState(() {
                        if (hasOtter) {
                          _score += 10;
                          _activeIndex = _rng.nextInt(9);
                        } else {
                          _score = max(0, _score - 3);
                        }
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      decoration: BoxDecoration(
                        color: hasOtter ? const Color(0xFFFFE0B2) : const Color(0xFFE8EEF7),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Center(
                        child: hasOtter
                            ? const OtterSprite(size: 64)
                            : const WaterRippleSprite(size: 56),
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
