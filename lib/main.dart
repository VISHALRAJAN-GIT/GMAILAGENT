import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:bitsdojo_window/bitsdojo_window.dart';

import 'windows_floating.dart';

// ─────────────────────────────────────────────
// 🔧 DEVELOPER: Set your AI agent API base URL
// ─────────────────────────────────────────────
const String kAiApiUrl = 'https://mock-ai-api.free.beeceptor.com/chat';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MailAIAgentApp());

  // Configure frameless window on Windows (ignore on Web)
  if (!kIsWeb && Platform.isWindows) {
    doWhenWindowReady(() {
      const iconSize = Size(88, 88);
      appWindow.size = iconSize;
      appWindow.minSize = iconSize;
      appWindow.alignment = Alignment.bottomRight;
      appWindow.title = 'Mail AI Agent';
      appWindow.show();
    });
  }
}

class MailAIAgentApp extends StatelessWidget {
  const MailAIAgentApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mail AI Agent',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4FC3F7),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: const WindowsFloatingScreen(),
    );
  }
}
