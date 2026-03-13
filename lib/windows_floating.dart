import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:bitsdojo_window/bitsdojo_window.dart';
import 'floating_icon.dart';
import 'popup_panel.dart';

class WindowsFloatingScreen extends StatefulWidget {
  const WindowsFloatingScreen({super.key});

  @override
  State<WindowsFloatingScreen> createState() => _WindowsFloatingScreenState();
}

class _WindowsFloatingScreenState extends State<WindowsFloatingScreen> {
  MailIconState _state = MailIconState.idle;
  bool _isExpanded = false;
  Offset _dragPosition = const Offset(0, 0);

  void _toggleExpanded() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (!kIsWeb) {
        if (_isExpanded) {
          appWindow.size = const Size(380, 520);
          _state = MailIconState.idle;
        } else {
          appWindow.size = const Size(90, 90);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          if (_isExpanded)
            Positioned.fill(
              child: GestureDetector(
                onTap: _toggleExpanded,
                behavior: HitTestBehavior.opaque,
                child: Container(color: Colors.black.withOpacity(0.05)), // Subtle dimming
              ),
            ),
          if (_isExpanded)
            Center(
              child: PopupPanel(
                onClose: _toggleExpanded,
              ),
            ),
          if (!_isExpanded)
            _buildDraggableIcon(),
        ],
      ),
    );
  }

  Widget _buildDraggableIcon() {
    if (!kIsWeb) {
      return MoveWindow(
        child: Align(
          alignment: Alignment.center,
          child: FloatingMailIcon(
            iconState: _state,
            onTap: _toggleExpanded,
          ),
        ),
      );
    }

    // Smoother Web Dragging logic
    return Positioned(
      right: 20 - _dragPosition.dx,
      bottom: 20 - _dragPosition.dy,
      child: GestureDetector(
        onPanUpdate: (details) {
          setState(() {
            _dragPosition += details.delta;
          });
        },
        child: FloatingMailIcon(
          iconState: _state,
          onTap: _toggleExpanded,
        ),
      ),
    );
  }
}
