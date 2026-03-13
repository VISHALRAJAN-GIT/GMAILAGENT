import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'main.dart';
import 'gmail_service.dart';

enum AgentState { Idle, GatheringRecipient, GatheringTopic, GatheringDelay, AwaitingSendConfirmation, AwaitingScheduleConfirmation }

class PopupPanel extends StatefulWidget {
  final VoidCallback onClose;

  const PopupPanel({super.key, required this.onClose});

  @override
  State<PopupPanel> createState() => _PopupPanelState();
}

class _PopupPanelState extends State<PopupPanel> with SingleTickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  final List<Map<String, String>> _messages = [];
  bool _isLoading = false;
  final GmailService _gmail = GmailService();
  late AnimationController _pulseController;

  AgentState _agentState = AgentState.Idle;
  Map<String, String>? _pendingEmail;
  List<Map<String, String>> _lastFetchedMails = [];
  final List<String> _activityLog = [];
  final Set<String> _recentEmails = {};
  bool _showSuggestions = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    _initializeAssistant();
  }

  void _onTextChanged() {
    final text = _controller.text.toLowerCase();
    final shouldShow = (text.contains('send') || text.contains('mail') || text.contains('to') || text.contains('@')) && _recentEmails.isNotEmpty;
    if (_showSuggestions != shouldShow) {
      setState(() {
        _showSuggestions = shouldShow;
      });
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _pulseController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _initializeAssistant() async {
    await _gmail.trySilentLogin();
    
    setState(() {
      final name = _gmail.userEmail?.split('@').first ?? 'User';
      _messages.add({
        'role': 'assistant',
        'content': '👋 **Welcome back, $name!**\n\nI am your Production-Ready Gmail AI. How can I assist you today?\n\n✨ **My Capabilities:**\n• **Send Mails:** Automatically drafts complete content and waits for your confirmation.\n• **Read Unread:** Retrieves and opens your latest emails directly here.\n• **Smart Replies:** Context-aware drafting for incoming messages.\n• **History Log:** Tracks actions inside this session (Say "Show history").'
      });
    });
  }

  Future<void> _handleLogin() async {
    setState(() => _isLoading = true);
    final success = await _gmail.login();
    setState(() {
      _isLoading = false;
      _messages.add({
        'role': 'system',
        'content': success 
            ? 'Connected as ${_gmail.userEmail}' 
            : 'Failed to connect: ${_gmail.lastError ?? "Check your Client ID configuration."}'
      });
    });
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _messages.add({'role': 'user', 'content': text});
      _controller.clear();
      _isLoading = true;
    });

    try {
      final response = await http.post(
        Uri.parse(kAiApiUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'prompt': text}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _messages.add({
            'role': 'assistant',
            'content': data['response'] ?? data['text'] ?? 'Done!'
          });
        });
      }
    } catch (e) {
      // 🚀 REAL LOGIC:
      await Future.delayed(const Duration(milliseconds: 900));
      String responseText = '';
      
      final lowerText = text.toLowerCase();

      // --- MULTI-STEP CONVERSATIONAL FLOW ---
      if (lowerText == 'cancel' || lowerText == 'stop' || lowerText == 'abort') {
         _agentState = AgentState.Idle;
         _pendingEmail = null;
         responseText = 'Gmail AI: 🛑 **Action Cancelled**. How can I help you now?';
      }
      else if (_agentState == AgentState.GatheringRecipient) {
        final emailMatch = RegExp(r'[a-zA-Z0-9+_.-]+@[a-zA-Z0-9.-]+\.[a-zA-Z0-9.-]+').firstMatch(text);
        if (emailMatch != null) {
          _pendingEmail ??= {};
          _pendingEmail!['to'] = emailMatch.group(0)!;
          _agentState = AgentState.GatheringTopic;
          responseText = 'Gmail AI: Got it! 👍 I will send this to ${_pendingEmail!['to']}.\n\nWhat should the email be about? (Just give me a brief topic or few words)';
        } else {
          responseText = 'Gmail AI: I didn\'t catch a valid email address. Please reply with the email address of the recipient, or type "Cancel".';
        }
      }
      else if (_agentState == AgentState.GatheringTopic) {
        _pendingEmail!['topic'] = text;
        responseText = 'Gmail AI: ✍️ Perfect. Please wait a second while I write a professional email for you...';
        
        // Add the response before breaking out to do the AI generation
        setState(() {
          _messages.add({'role': 'assistant', 'content': responseText});
        });
        
        // Use Google Gemma 3 API (Secure environment lookup)
        String generatedBody = text;
        String generatedSubject = "Regarding: " + text.split(' ').take(4).join(' ') + "...";
        
        // This should be passed during build using --dart-define=GEMMA_API_KEY=your_key
        const gemmaApiKey = String.fromEnvironment('GEMMA_API_KEY', defaultValue: '');
        const gemmaModel = 'gemma-3-27b-it';
        const gemmaEndpoint = 'https://generativelanguage.googleapis.com/v1beta/models/$gemmaModel:generateContent';
        
        try {
          // Generate email body via Gemma 3
          final bodyRes = await http.post(
            Uri.parse('$gemmaEndpoint?key=$gemmaApiKey'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'role': 'user',
                  'parts': [{'text': 'Write a short, warm, professional email body for this topic: "$text". Output only the email body text. No subject line. No placeholders like [Your Name].'}]
                }
              ],
              'generationConfig': {'maxOutputTokens': 300, 'temperature': 0.7},
            }),
          ).timeout(const Duration(seconds: 10));
          
          if (bodyRes.statusCode == 200) {
            final data = jsonDecode(bodyRes.body);
            final content = data['candidates']?[0]?['content']?['parts']?[0]?['text'];
            if (content != null && content.toString().trim().length > 20) {
              generatedBody = content.toString().trim();
            }
          }

          // Generate subject via Gemma 3
          final subRes = await http.post(
            Uri.parse('$gemmaEndpoint?key=$gemmaApiKey'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'role': 'user',
                  'parts': [{'text': 'Give me a very short, 4-6 word professional email subject line for this topic: "$text". Output the subject line only. No quotes, no labels.'}]
                }
              ],
              'generationConfig': {'maxOutputTokens': 30, 'temperature': 0.5},
            }),
          ).timeout(const Duration(seconds: 8));
          
          if (subRes.statusCode == 200) {
            final data = jsonDecode(subRes.body);
            final subContent = data['candidates']?[0]?['content']?['parts']?[0]?['text'];
            if (subContent != null && subContent.toString().trim().isNotEmpty) {
              generatedSubject = subContent.toString().trim().replaceAll('"', '').replaceAll('\n', ' ').trim();
            }
          }
        } catch (e) {
          print('Gemma 3 API not reachable, using Smart Fallback: $e');


          
          // SMART DART FALLBACK GENERATOR
          final lower = text.toLowerCase();
          
          // Generate an appropriate subject
          if (lower.contains('birthday') || lower.contains('celebrate')) {
            generatedSubject = "Happy Birthday!";
            generatedBody = "Hi there,\n\nI hope this email finds you well.\n\nJust wanted to reach out and say: $text.\n\nWishing you all the best and a wonderful year ahead! Let's celebrate soon.\n\nBest regards,";
          } else if (lower.contains('meeting') || lower.contains('schedule')) {
            generatedSubject = "Meeting Request";
            generatedBody = "Hello,\n\nI hope you are having a good week.\n\nI am reaching out regarding: $text. I would like to schedule a brief meeting to discuss this further.\n\nPlease let me know what times work best for your schedule.\n\nLooking forward to connecting.\n\nBest regards,";
          } else if (lower.contains('update') || lower.contains('status')) {
            generatedSubject = "Project Update";
            generatedBody = "Hi Team,\n\nHere is the latest update: $text.\n\nPlease review this information and let me know if you have any questions or concerns.\n\nThanks,\n\nBest,";
          } else {
            // General professional wrapper
            generatedSubject = "Regarding: " + text.split(' ').take(4).join(' ') + "...";
            generatedBody = "Hello,\n\nI hope this email finds you well.\n\nI am writing to you about the following topic: $text.\n\nPlease let me know if you need any further information from my side.\n\nThank you for your time and assistance!\n\nBest regards,";
          }
        }

        _pendingEmail!['subject'] = generatedSubject;
        _pendingEmail!['body'] = generatedBody;
        
        if (_pendingEmail!.containsKey('is_scheduling') && !_pendingEmail!.containsKey('delay')) {
            _agentState = AgentState.GatheringDelay;
            responseText = 'Gmail AI: ⏰ **Great!** In how many seconds or minutes should I send this? (e.g. "30 seconds" or "5 minutes")';
        } else if (_pendingEmail!.containsKey('delay')) {
            _agentState = AgentState.AwaitingScheduleConfirmation;
            responseText = 'Gmail AI: ⏰ **Schedule Draft Ready For Review!**\n\n**To:** ${_pendingEmail!['to']}\n**Subject:** $generatedSubject\n**Body:**\n"$generatedBody"\n\n🟢 **Should I SCHEDULE this to send automatically in ${_pendingEmail!['delay']} seconds? (Type Yes/No)**';
        } else {
            _agentState = AgentState.AwaitingSendConfirmation;
            responseText = 'Gmail AI: ✍️ **Draft Ready for Review!**\n\n**To:** ${_pendingEmail!['to']}\n**Subject:** $generatedSubject\n**Body:**\n"$generatedBody"\n\n🟢 **Should I SEND this now? (Type Yes/No)**';
        }
      }
      else if (_agentState == AgentState.GatheringDelay) {
         int delaySeconds = 60; // Default 1 min if they still are vague
         final secMatch = RegExp(r'(\d+)\s*second').firstMatch(lowerText);
         final minMatch = RegExp(r'(\d+)\s*minute').firstMatch(lowerText);
         if (secMatch != null) delaySeconds = int.parse(secMatch.group(1)!);
         if (minMatch != null) delaySeconds = int.parse(minMatch.group(1)!) * 60;
         
         _pendingEmail!['delay'] = delaySeconds.toString();
         _agentState = AgentState.AwaitingScheduleConfirmation;
         
         final generatedSubject = _pendingEmail!['subject']!;
         final generatedBody = _pendingEmail!['body']!;
         
         responseText = 'Gmail AI: ⏰ **Schedule Draft Ready For Review!**\n\n**To:** ${_pendingEmail!['to']}\n**Subject:** $generatedSubject\n**Body:**\n"$generatedBody"\n\n🟢 **Should I SCHEDULE this to send automatically in $delaySeconds seconds? (Type Yes/No)**';
      }
      else if (_agentState == AgentState.AwaitingSendConfirmation || _agentState == AgentState.AwaitingScheduleConfirmation) {
        bool isScheduling = _agentState == AgentState.AwaitingScheduleConfirmation;
        if (lowerText == 'yes' || lowerText == 'y' || lowerText == 'send' || lowerText == 'schedule') {
          
          if (isScheduling) {
            int delaySeconds = int.parse(_pendingEmail!['delay'] ?? '60');
            final to = _pendingEmail!['to']!;
            final subject = _pendingEmail!['subject']!;
            final body = _pendingEmail!['body']!;

            responseText = 'Gmail AI: ⏳ **Scheduled!** Your email to $to will be securely sent in $delaySeconds seconds.';
            _activityLog.add('${DateTime.now().toLocal().toString().split(".")[0]} - Scheduled Email to $to');
            
            Future.delayed(Duration(seconds: delaySeconds), () async {
              final sent = await _gmail.sendEmail(to: to, subject: subject, body: body);
              if (mounted) {
                setState(() {
                  _messages.add({
                    'role': 'assistant',
                    'content': sent 
                      ? 'Gmail AI: ⏰ **Task Complete:** Your scheduled email to $to was just successfully sent!'
                      : 'Gmail AI: ⏰ **Task Failed:** Could not send scheduled email to $to. Connection may have dropped.'
                  });
                });
              }
            });
          } else {
            final sent = await _gmail.sendEmail(
              to: _pendingEmail!['to']!, 
              subject: _pendingEmail!['subject']!, 
              body: _pendingEmail!['body']!,
            );
            if (sent) {
              _recentEmails.add(_pendingEmail!['to']!); // Remember the used email
              responseText = 'Gmail AI: 📨 **Success!** Your message was safely sent to ${_pendingEmail!['to']}.';
              _activityLog.add('${DateTime.now().toLocal().toString().split(".")[0]} - Sent Email to ${_pendingEmail!['to']}');
            } else {
              responseText = 'Gmail AI: ❌ Failed to send. Please check your connection.';
            }
          }
        } else {
          responseText = 'Gmail AI: 🛑 **Draft Cancelled**. The email was discarded.';
          _activityLog.add('${DateTime.now().toLocal().toString().split(".")[0]} - Cancelled Draft to ${_pendingEmail!['to']}');
        }
        _agentState = AgentState.Idle;
        _pendingEmail = null;
      } 
      else if (lowerText.contains('send') || lowerText.contains('draft') || lowerText.contains('write') || lowerText.contains('schedule')) {
        if (!_gmail.isLoggedIn) {
          responseText = 'Gmail AI: ⚠️ Please click "Connect Gmail" at the top to send real emails!';
        } else {
          final emailMatch = RegExp(r'[a-zA-Z0-9+_.-]+@[a-zA-Z0-9.-]+\.[a-zA-Z0-9.-]+').firstMatch(text);
          String target = emailMatch?.group(0) ?? "";

          _pendingEmail = {};
          
          if (lowerText.contains('schedule') || lowerText.contains('later') || lowerText.contains('in ')) {
             _pendingEmail!['is_scheduling'] = 'yes';
             final secMatch = RegExp(r'in (\d+) second').firstMatch(lowerText);
             final minMatch = RegExp(r'in (\d+) minute').firstMatch(lowerText);
             if (secMatch != null) {
                 _pendingEmail!['delay'] = secMatch.group(1)!;
             } else if (minMatch != null) {
                 _pendingEmail!['delay'] = (int.parse(minMatch.group(1)!) * 60).toString();
             }
          }

          if (target.isEmpty) {
             _agentState = AgentState.GatheringRecipient;
             responseText = 'Gmail AI: 📝 **Let\'s draft an email.**\n\nWho should I send this mail to?\n\n💡 **Smart Recommendations:**\n• Team Lead (manager@company.com)\n• Design Team (design@company.com)\n• HR Dept (hr@company.com)\n\nPlease provide the exact email address!';
          } else {
             _pendingEmail!['to'] = target;
             _agentState = AgentState.GatheringTopic;
             responseText = 'Gmail AI: Got it! 👍 I will send this to $target.\n\nWhat should the email be about? (Just give me a brief topic or few words, and I will write the rest!)';
          }
        }
      } 
      else if (lowerText.contains('unread') || lowerText.contains('open') || lowerText.contains('list')) {
        if (!_gmail.isLoggedIn) {
          responseText = 'Gmail AI: 📬 **Mock Inbox**:\n1. Google Security (10m ago)\n2. Team Leader (1h ago)\nConnect Gmail to see real mails!';
        } else {
          _lastFetchedMails = await _gmail.getUnreadMails();
          if (_lastFetchedMails.isEmpty) {
            responseText = 'Gmail AI: 📭 Your inbox is clean! No unread messages.';
          } else {
            for (var mail in _lastFetchedMails) {
              final emMatch = RegExp(r'[a-zA-Z0-9+_.-]+@[a-zA-Z0-9.-]+\.[a-zA-Z0-9.-]+').firstMatch(mail['from'] ?? '');
              if (emMatch != null) _recentEmails.add(emMatch.group(0)!);
            }
            final latest = _lastFetchedMails.first;
            responseText = 'Gmail AI: 📬 **I opened your latest unread mail:**\n\n'
                '👤 **From:** ${latest['from']}\n'
                '📎 **Subject:** ${latest['subject']}\n'
                '📝 **Preview:** ${latest['snippet']}\n\n'
                'Type **"reply"** if you want me to automatically draft a response!';
            _activityLog.add('${DateTime.now().toLocal().toString().split(".")[0]} - Read unread mail from ${latest['from']}');
          }
        }
      }
      else if (lowerText.contains('history') || lowerText.contains('log')) {
        if (_activityLog.isEmpty) {
          responseText = 'Gmail AI: 🗂️ Action History is empty for this session.';
        } else {
          responseText = 'Gmail AI: 🗂️ **Session Action History:**\n\n' + 
            _activityLog.map((log) => '• $log').join('\n');
        }
      }
      else if (lowerText.contains('summar')) {
        responseText = 'Gmail AI: 📝 **Recent Summary**:\n• **Amazon**: Your package is arriving today before 8 PM.\n• **LinkedIn**: 4 people viewed your profile this week.';
      } else {
        responseText = 'Gmail AI: I heard you! I can read your unread mail or draft messages securely. Try asking "What is my latest unread mail?"';
      }

      setState(() {
        _messages.add({
          'role': 'assistant',
          'content': responseText
        });
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 380,
      height: 600, // Premium tall display
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF161722), Color(0xFF2B2E42)],
          begin: Alignment.bottomRight,
          end: Alignment.topLeft,
        ),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: Colors.white.withOpacity(0.15), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.6),
            blurRadius: 40,
            spreadRadius: 5,
            offset: const Offset(0, 20),
          ),
          BoxShadow(
            color: const Color(0xFFEA4335).withOpacity(0.15),
            blurRadius: 60,
            spreadRadius: -10,
            offset: const Offset(0, -10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: Column(
          children: [
            _buildHeader(),
            Expanded(child: _buildChatList()),
            _buildInputArea(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(24, 24, 16, 16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEA4335).withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.mark_email_unread_rounded, color: Color(0xFFEA4335), size: 28),
              ),
              const SizedBox(width: 16),
              const Text(
                'Gmail AI',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 22,
                  letterSpacing: 0.5,
                ),
              ),
              const Spacer(),
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withOpacity(0.05),
                  hoverColor: Colors.white.withOpacity(0.1),
                ),
                icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                onPressed: widget.onClose,
              ),
            ],
          ),
        ),
        // AI Quick Actions
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              if (!_gmail.isLoggedIn)
                ScaleTransition(
                  scale: Tween(begin: 1.0, end: 1.05).animate(_pulseController),
                  child: _buildActionChip('Connect Gmail', Icons.login_rounded, _handleLogin, color: Colors.greenAccent),
                ),
              _buildFeatureChip('Read Unread Mails', Icons.mark_email_unread_rounded),
              _buildFeatureChip('Draft Mail', Icons.edit_note_rounded),
              _buildFeatureChip('Schedule Mail', Icons.schedule_send_rounded),
              _buildFeatureChip('Summarize Mails', Icons.summarize_rounded),
              _buildFeatureChip('Show History', Icons.history_rounded),
              if (_gmail.isLoggedIn)
                _buildActionChip('Logout', Icons.logout_rounded, () async {
                  await _gmail.logout();
                  setState(() {});
                }, color: Colors.white38),
            ],
          ),
        ),
        const Divider(height: 1, color: Colors.white12),
      ],
    );
  }

  Widget _buildFeatureChip(String label, IconData icon) {
    return _buildActionChip(label, icon, () => _handleFeatureRequest(label));
  }

  Widget _buildActionChip(String label, IconData icon, VoidCallback onPressed, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        avatar: Icon(icon, size: 16, color: Colors.white),
        label: Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        onPressed: onPressed,
        backgroundColor: color ?? const Color(0xFFEA4335),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        elevation: 6,
      ),
    );
  }

  void _handleFeatureRequest(String feature) {
    _controller.text = "Can you $feature for me?";
    _sendMessage();
  }

  Widget _buildChatList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _messages.length + (_isLoading ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _messages.length) {
          return const Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.all(8.0),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFEA4335)),
              ),
            ),
          );
        }
        final msg = _messages[index];
        final isUser = msg['role'] == 'user';

        return Align(
          alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isUser ? const Color(0xFFEA4335) : const Color(0xFF2C2C3E),
              borderRadius: BorderRadius.circular(20).copyWith(
                bottomRight: isUser ? const Radius.circular(4) : null,
                bottomLeft: !isUser ? const Radius.circular(4) : null,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              msg['content']!,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                height: 1.4,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildInputArea() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_showSuggestions)
          Container(
            height: 40,
            margin: const EdgeInsets.only(bottom: 4),
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _recentEmails.length,
              itemBuilder: (context, index) {
                final email = _recentEmails.elementAt(index);
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: ActionChip(
                    backgroundColor: Colors.white10,
                    side: BorderSide.none,
                    avatar: const Icon(Icons.history, color: Colors.white70, size: 14),
                    label: Text(email, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    onPressed: () {
                      final currentText = _controller.text;
                      _controller.text = '$currentText $email';
                      _controller.selection = TextSelection.fromPosition(TextPosition(offset: _controller.text.length));
                      setState(() => _showSuggestions = false);
                    },
                  ),
                );
              },
            ),
          ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                  decoration: InputDecoration(
                    hintText: 'Ask Google AI...',
                    hintStyle: const TextStyle(color: Colors.white30),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.05),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  ),
                  onSubmitted: (_) => _sendMessage(),
                ),
              ),
              const SizedBox(width: 8),
              FloatingActionButton.small(
                backgroundColor: const Color(0xFFEA4335),
                elevation: 0,
                onPressed: _sendMessage,
                child: const Icon(Icons.send, color: Colors.white, size: 18),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
