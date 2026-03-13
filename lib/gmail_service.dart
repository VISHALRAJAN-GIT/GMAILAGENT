import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/gmail/v1.dart';
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'dart:convert';

class GmailService {
  static final GmailService _instance = GmailService._internal();
  factory GmailService() => _instance;
  GmailService._internal();

  // ────────────────────────────────────────────────────────
  // 🔑 DEVELOPER: Get your Client ID from Google Cloud Console
  // https://console.cloud.google.com/apis/credentials
  // ────────────────────────────────────────────────────────
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    clientId: '1070126318-clqi16ov2o6lpg2ji28va9j33nk8nj27.apps.googleusercontent.com',
    scopes: [
      GmailApi.gmailSendScope,
      GmailApi.gmailReadonlyScope,
      GmailApi.gmailComposeScope,
    ],
  );

  GoogleSignInAccount? _currentUser;

  String? lastError;

  Future<bool> login() async {
    try {
      lastError = null;
      // Try silent sign in first to see if session is still active
      _currentUser = await _googleSignIn.signInSilently();
      if (_currentUser == null) {
        _currentUser = await _googleSignIn.signIn();
      }
      return _currentUser != null;
    } catch (e) {
      lastError = e.toString();
      if (lastError!.contains('access_denied')) {
        lastError = "Access Blocked: Ensure your email is in 'Test Users' AND 'http://localhost' is an Authorized Origin.";
      }
      print('Login failed: $e');
      return false;
    }
  }

  Future<bool> trySilentLogin() async {
    try {
      _currentUser = await _googleSignIn.signInSilently();
      return _currentUser != null;
    } catch (e) {
      return false;
    }
  }

  Future<void> logout() async {
    await _googleSignIn.signOut();
    _currentUser = null;
  }

  bool get isLoggedIn => _currentUser != null;
  String? get userEmail => _currentUser?.email;

  Future<bool> sendEmail({required String to, required String subject, required String body}) async {
    if (_currentUser == null) return false;

    try {
      final httpClient = (await _googleSignIn.authenticatedClient())!;
      final gmailApi = GmailApi(httpClient);

      final message = Message();
      final rawContent = 'To: $to\r\n'
          'Subject: $subject\r\n'
          'Content-Type: text/plain; charset=utf-8\r\n\r\n'
          '$body';
      
      message.raw = base64Url.encode(utf8.encode(rawContent)).replaceAll('=', '');

      await gmailApi.users.messages.send(message, 'me');
      return true;
    } catch (e) {
      print('Failed to send email: $e');
      return false;
    }
  }

  Future<List<Map<String, String>>> getUnreadMails() async {
    if (_currentUser == null) return [];

    try {
      final httpClient = (await _googleSignIn.authenticatedClient())!;
      final gmailApi = GmailApi(httpClient);

      final list = await gmailApi.users.messages.list('me', q: 'is:unread', maxResults: 5);
      if (list.messages == null) return [];

      List<Map<String, String>> result = [];
      for (var msg in list.messages!) {
        final detail = await gmailApi.users.messages.get('me', msg.id!);
        final headers = detail.payload?.headers;
        
        String from = 'Unknown';
        String subject = 'No Subject';

        if (headers != null) {
          for (var header in headers) {
            if (header.name == 'From') from = header.value ?? from;
            if (header.name == 'Subject') subject = header.value ?? subject;
          }
        }
        
        result.add({
          'id': msg.id ?? '',
          'threadId': msg.threadId ?? '',
          'from': from, 
          'subject': subject,
          'snippet': detail.snippet ?? 'No content preview available.',
        });
      }
      return result;
    } catch (e) {
      print('Failed to fetch unread: $e');
      return [];
    }
  }
}
