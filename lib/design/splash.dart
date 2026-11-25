import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:material_ui/material_ui.dart';

class SplashGate extends StatefulWidget {
  const SplashGate({
    super.key,
    required this.child,
    this.waitForPoster = false,
  });
  final Widget child;
  final bool waitForPoster;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate>
    with SingleTickerProviderStateMixin {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
    animationBehavior: AnimationBehavior.preserve,
  );
  bool finished = false;
  bool get immersive =>
      widget.waitForPoster &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    if (immersive)
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (!mounted) return;
    if (!widget.waitForPoster) _start();
  }

  bool started = false;
  void _start() {
    if (!mounted || started) return;
    started = true;
    clock.forward().whenCompleteOrCancel(() {
      if (mounted && clock.isCompleted) {
        if (immersive)
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        setState(() => finished = true);
      }
    });
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Offstage(offstage: !finished, child: widget.child),
      if (!finished)
        ColoredBox(
          color: const Color(0xff19071d),
          child: Image.asset(
            'assets/brand/logo.png',
            key: const ValueKey('launch-logo'),
            fit: BoxFit.contain,
            frameBuilder: (_, image, frame, _) {
              if (frame != null && !started)
                WidgetsBinding.instance.addPostFrameCallback((_) => _start());
              return image;
            },
            semanticLabel: 'Quraishi Tailor',
          ),
        ),
    ],
  );
}
