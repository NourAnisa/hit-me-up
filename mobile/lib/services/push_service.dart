import 'api_client.dart';

/// Push notification registration service.
/// Ready to plug in Firebase Messaging (`firebase_messaging`) once `google-services.json`
/// / `GoogleService-Info.plist` is added from Firebase Console.
class PushService {
  Future<void> registerToken(String token) async {
    if (token.isEmpty) return;
    try {
      await apiClient.updateMe({'push_token': token});
    } catch (_) {}
  }
}

final pushService = PushService();
