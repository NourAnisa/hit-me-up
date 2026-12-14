import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../widgets/game_sprites.dart';

class GunStrikeGame extends StatefulWidget {
  const GunStrikeGame({super.key});

  @override
  State<GunStrikeGame> createState() => _GunStrikeGameState();
}

class _GunStrikeGameState extends State<GunStrikeGame> {
  final _rng = Random();
  String _phase = 'idle'; // idle | wait | fire | done
  DateTime? _fireTime;
  int _reactionMs = 0;
  int _score = 0;
  Timer? _delayTimer;

  void _start() {
    _delayTimer?.cancel();
    setState(() {
      _phase = 'wait';
      _reactionMs = 0;
      _score = 0;
    });
    final waitMs = 1500 + _rng.nextInt(3000);
    _delayTimer = Timer(Duration(milliseconds: waitMs), () {
      if (!mounted) return;
      setState(() {
        _phase = 'fire';
        _fireTime = DateTime.now();
      });
    });
  }

  Future<void> _tap() async {
    if (_phase == 'wait') {
      _delayTimer?.cancel();
      setState(() => _phase = 'idle');
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Terlalu cepat! Coba lagi.')));
      return;
    }
    if (_phase == 'fire' && _fireTime != null) {
      final ms = DateTime.now().difference(_fireTime!).inMilliseconds;
      final score = max(10, 1000 - ms);
      setState(() {
        _reactionMs = ms;
        _score = score;
        _phase = 'done';
      });
      try {
        await apiClient.submitScore(gameType: 'gun_strike', score: score, durationMs: ms);
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bg = _phase == 'fire'
        ? Colors.redAccent
        : _phase == 'wait'
            ? Colors.amber.shade700
            : Theme.of(context).colorScheme.surface;

    return Scaffold(
      appBar: AppBar(title: const Text('Gun Strike')),
      body: GestureDetector(
        onTap: _tap,
        child: Container(
          color: bg,
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CrosshairSprite(
                size: 96,
                color: _phase == 'fire' ? Colors.white : const Color(0xFFFF6B00),
              ),
              const SizedBox(height: 24),
              Text(
                _phase == 'idle'
                    ? 'Siap adu refleks?'
                    : _phase == 'wait'
                        ? 'Tunggu sinyal...'
                        : _phase == 'fire'
                            ? 'FIRE! TAP SEKARANG!'
                            : 'Refleks: ${_reactionMs}ms\nSkor: $_score',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 32),
              if (_phase == 'idle' || _phase == 'done')
                FilledButton(onPressed: _start, child: const Text('Mulai')),
            ],
          ),
        ),
      ),
    );
  }
}
