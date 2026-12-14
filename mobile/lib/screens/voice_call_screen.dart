import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../main.dart';
import '../services/ws_service.dart';

/// Ultra-lightweight P2P WebRTC Voice Call screen (audio-only, Web + Android + iOS)
class VoiceCallScreen extends StatefulWidget {
  final String peerUserId;
  final String peerName;
  final String myName;
  final bool isCaller;
  final String? incomingOfferSdp;

  const VoiceCallScreen({
    super.key,
    required this.peerUserId,
    required this.peerName,
    required this.myName,
    required this.isCaller,
    this.incomingOfferSdp,
  });

  @override
  State<VoiceCallScreen> createState() => _VoiceCallScreenState();
}

class _VoiceCallScreenState extends State<VoiceCallScreen> {
  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  Timer? _callTimer;
  int _seconds = 0;
  bool _muted = false;
  bool _speaker = true;
  String _status = 'Menghubungkan...';
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _status = widget.isCaller ? 'Memanggil ${widget.peerName}...' : 'Menghubungkan...';
    _initCall();
  }

  Future<void> _initCall() async {
    setState(() {
      _errorMsg = null;
      _status = widget.isCaller ? 'Memanggil ${widget.peerName}...' : 'Menghubungkan...';
    });
    try {
      await _remoteRenderer.initialize();

      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': false,
      });

      final config = {
        'iceServers': [
          {'urls': 'stun:stun.l.google.com:19302'},
          {'urls': 'stun:stun1.l.google.com:19302'},
        ],
      };

      _pc = await createPeerConnection(config);
      for (final track in _localStream!.getTracks()) {
        await _pc!.addTrack(track, _localStream!);
      }

      // Required on Web browsers (Chrome/Edge/Safari) to play incoming WebRTC audio
      _pc!.onTrack = (RTCTrackEvent event) {
        if (event.streams.isNotEmpty) {
          _remoteRenderer.srcObject = event.streams[0];
        }
      };

      _pc!.onIceCandidate = (RTCIceCandidate c) {
        if (c.candidate == null) return;
        wsService.send({
          'type': 'call_ice',
          'peer_user_id': widget.peerUserId,
          'candidate': {
            'candidate': c.candidate,
            'sdpMid': c.sdpMid,
            'sdpMLineIndex': c.sdpMLineIndex,
          },
        });
      };

      _pc!.onConnectionState = (RTCPeerConnectionState state) {
        if (!mounted) return;
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          setState(() => _status = 'Connected');
          _startTimer();
        } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected ||
            state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          _hangUp(notifyPeer: false);
        }
      };

      _wsSub?.cancel();
      _wsSub = wsService.events.listen((event) async {
        if (event['from_user_id'] != widget.peerUserId) return;
        final type = event['type'];
        if (type == 'call_answer' && event['sdp'] != null) {
          await _pc?.setRemoteDescription(
            RTCSessionDescription(event['sdp'] as String, 'answer'),
          );
          if (mounted) {
            setState(() => _status = 'Connected');
            _startTimer();
          }
        } else if (type == 'call_ice' && event['candidate'] is Map) {
          final c = Map<String, dynamic>.from(event['candidate'] as Map);
          await _pc?.addCandidate(
            RTCIceCandidate(
              c['candidate'] as String?,
              c['sdpMid'] as String?,
              c['sdpMLineIndex'] as int?,
            ),
          );
        } else if (type == 'call_end' || type == 'call_reject') {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(type == 'call_reject' ? 'Panggilan ditolak' : 'Panggilan berakhir')),
            );
            _hangUp(notifyPeer: false);
          }
        }
      });

      if (widget.isCaller) {
        final offer = await _pc!.createOffer({'offerToReceiveAudio': 1});
        await _pc!.setLocalDescription(offer);
        wsService.send({
          'type': 'call_offer',
          'peer_user_id': widget.peerUserId,
          'caller_name': widget.myName,
          'sdp': offer.sdp,
        });
      } else if (widget.incomingOfferSdp != null) {
        await _pc!.setRemoteDescription(
          RTCSessionDescription(widget.incomingOfferSdp!, 'offer'),
        );
        final answer = await _pc!.createAnswer({'offerToReceiveAudio': 1});
        await _pc!.setLocalDescription(answer);
        wsService.send({
          'type': 'call_answer',
          'peer_user_id': widget.peerUserId,
          'sdp': answer.sdp,
        });
        if (mounted) {
          setState(() => _status = 'Connected');
          _startTimer();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = 'Izin Mikrofon Diperlukan';
          _errorMsg =
              'Izinkan akses Mikrofon di browser/HP lalu tekan Coba Lagi.\n($e)';
        });
      }
    }
  }

  void _startTimer() {
    if (_callTimer != null) return;
    _callTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _seconds++);
    });
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    for (final t in _localStream?.getAudioTracks() ?? const []) {
      t.enabled = !_muted;
    }
  }

  Future<void> _toggleSpeaker() async {
    setState(() => _speaker = !_speaker);
    try {
      await Helper.setSpeakerphoneOn(_speaker);
    } catch (_) {}
  }

  Future<void> _hangUp({bool notifyPeer = true}) async {
    if (notifyPeer) {
      wsService.send({'type': 'call_end', 'peer_user_id': widget.peerUserId});
    }
    _callTimer?.cancel();
    _wsSub?.cancel();
    _localStream?.getTracks().forEach((t) => t.stop());
    await _localStream?.dispose();
    await _pc?.close();
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _callTimer?.cancel();
    _wsSub?.cancel();
    _localStream?.getTracks().forEach((t) => t.stop());
    _localStream?.dispose();
    _remoteRenderer.dispose();
    _pc?.close();
    super.dispose();
  }

  String _formatDuration(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kHitMeUpNavy,
      body: SafeArea(
        child: Stack(
          children: [
            // Hidden 1x1 renderer so Web browsers play incoming WebRTC audio track
            SizedBox(width: 1, height: 1, child: RTCVideoView(_remoteRenderer)),
            Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 24),
                  child: Text(
                    'Otter Voice Call',
                    style: TextStyle(color: Colors.white70, fontSize: 15, letterSpacing: 0.5),
                  ),
                ),
                Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white54, width: 2.5),
                          ),
                          child: CircleAvatar(
                            radius: 40,
                            backgroundColor: Colors.white24,
                            child: Text(
                              widget.myName.trim().isEmpty ? '?' : widget.myName.trim()[0].toUpperCase(),
                              style: const TextStyle(fontSize: 32, color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: Text(
                            _status == 'Connected' ? _formatDuration(_seconds) : '•••',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: kHitMeUpOrange, width: 3),
                          ),
                          child: CircleAvatar(
                            radius: 40,
                            backgroundColor: Colors.white24,
                            child: Text(
                              widget.peerName.trim().isEmpty ? '?' : widget.peerName.trim()[0].toUpperCase(),
                              style: const TextStyle(fontSize: 32, color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Text(
                      widget.peerName,
                      style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _status,
                      style: const TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                    if (_errorMsg != null) ...[
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Text(
                          _errorMsg!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.amberAccent, fontSize: 13),
                        ),
                      ),
                      const SizedBox(height: 10),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: kHitMeUpOrange),
                        onPressed: _initCall,
                        child: const Text('Coba Lagi'),
                      ),
                    ] else ...[
                      const SizedBox(height: 18),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 28),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            _TopicPill(label: 'Kopi & Nongkrong', highlight: true),
                            _TopicPill(label: 'Musik'),
                            _TopicPill(label: 'Mini-Game Otter'),
                            _TopicPill(label: 'Travel'),
                            _TopicPill(label: 'Film'),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 40),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _CallBtn(
                        icon: _muted ? Icons.mic_off : Icons.mic,
                        label: _muted ? 'Unmute' : 'Mute',
                        color: _muted ? kHitMeUpOrange : Colors.white24,
                        onTap: _toggleMute,
                      ),
                      _CallBtn(
                        icon: Icons.call_end,
                        label: 'End',
                        color: Colors.redAccent,
                        size: 68,
                        onTap: () => _hangUp(notifyPeer: true),
                      ),
                      _CallBtn(
                        icon: _speaker ? Icons.volume_up : Icons.hearing,
                        label: 'Speaker',
                        color: _speaker ? kHitMeUpOrange : Colors.white24,
                        onTap: _toggleSpeaker,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CallBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final double size;
  final VoidCallback onTap;

  const _CallBtn({
    required this.icon,
    required this.label,
    required this.color,
    this.size = 56,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(40),
          onTap: onTap,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: size * 0.45),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      ],
    );
  }
}

class _TopicPill extends StatelessWidget {
  final String label;
  final bool highlight;
  const _TopicPill({required this.label, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: highlight ? kHitMeUpOrange : Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: highlight ? kHitMeUpOrange : Colors.white30),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
      ),
    );
  }
}
