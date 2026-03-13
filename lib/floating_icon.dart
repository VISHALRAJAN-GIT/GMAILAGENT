import 'package:flutter/material.dart';

enum MailIconState { idle, mailAlert }

class FloatingMailIcon extends StatefulWidget {
  final MailIconState iconState;
  final VoidCallback onTap;

  const FloatingMailIcon({
    super.key,
    required this.iconState,
    required this.onTap,
  });

  @override
  State<FloatingMailIcon> createState() => _FloatingMailIconState();
}

class _FloatingMailIconState extends State<FloatingMailIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bool isAlert = widget.iconState == MailIconState.mailAlert;

    return GestureDetector(
      onTap: widget.onTap,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFF2A5F), Color(0xFFFF6A00)], // Stunning vibrant AI Red to Orange
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF2A5F).withOpacity(0.6), // Glowing red aura
                blurRadius: 28,
                spreadRadius: 4,
                offset: const Offset(0, 8),
              ),
              BoxShadow(
                color: Colors.white.withOpacity(0.3), // Top white rim light reflection
                blurRadius: 10,
                spreadRadius: -2,
                offset: const Offset(0, -3),
              ),
            ],
            border: Border.all(
              color: Colors.white.withOpacity(0.25),
              width: 1.5,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Premium Icon Inner Glow
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Colors.white.withOpacity(0.2), blurRadius: 15)],
                ),
              ),
              // Gmail 'M' Style Icon
              CustomPaint(
                size: const Size(36, 28),
                painter: _GmailIconPainter(
                  color: Colors.white,
                ),
              ),
              if (isAlert)
                Positioned(
                  right: 18,
                  top: 18,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: const Color(0xFF00E676), // Bright neon green for an alert on red
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(color: const Color(0xFF00E676).withOpacity(0.8), blurRadius: 8),
                      ],
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GmailIconPainter extends CustomPainter {
  final Color color;
  _GmailIconPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    // Modern minimal Gmail M
    path.moveTo(0, size.height);
    path.lineTo(0, 4);
    path.quadraticBezierTo(0, 0, 4, 0);
    path.lineTo(size.width / 2, size.height * 0.5);
    path.lineTo(size.width - 4, 0);
    path.quadraticBezierTo(size.width, 0, size.width, 4);
    path.lineTo(size.width, size.height);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
