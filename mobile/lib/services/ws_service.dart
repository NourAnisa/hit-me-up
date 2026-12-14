import 'dart:async';
import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../config/app_config.dart';

class WsService {
  WebSocketChannel? _channel;
  Timer? _pingTimer;
  final _events = StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get events => _events.stream;

  void connect() {
    disconnect();
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    if (token == null || token.isEmpty) return;

    final uri = Uri.parse('${AppConfig.wsBaseUrl}/ws?token=$token');
    _channel = WebSocketChannel.connect(uri);

    _channel!.stream.listen(
      (raw) {
        if (raw is String) {
          try {
            final decoded = jsonDecode(raw);
            if (decoded is Map<String, dynamic>) {
              _events.add(decoded);
            }
          } catch (_) {}
        }
      },
      onDone: () => _scheduleReconnect(),
      onError: (_) => _scheduleReconnect(),
    );

    _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      send({'type': 'ping'});
    });
  }

  void send(Map<String, dynamic> data) {
    _channel?.sink.add(jsonEncode(data));
  }

  void _scheduleReconnect() {
    _pingTimer?.cancel();
    Future.delayed(const Duration(seconds: 4), () {
      if (Supabase.instance.client.auth.currentSession != null) {
        connect();
      }
    });
  }

  void disconnect() {
    _pingTimer?.cancel();
    _channel?.sink.close();
    _channel = null;
  }
}

final wsService = WsService();
