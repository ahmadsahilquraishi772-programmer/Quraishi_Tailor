import 'package:material_ui/material_ui.dart';

class SplashGate extends StatefulWidget {
  const SplashGate({super.key, required this.child});
  final Widget child;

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

  @override
  void initState() {
    super.initState();
    clock.forward().whenCompleteOrCancel(() {
      if (mounted && clock.isCompleted) setState(() => finished = true);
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
            'assets/brand/launch.png',
            fit: BoxFit.contain,
            semanticLabel: 'Quraishi Tailor',
          ),
        ),
    ],
  );
}
