import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../brand.dart';

/// The opening splash: the Tastebook wordmark on the brand background, then a
/// soft fade into the app. The app ([next]) is built underneath from the first
/// frame and the splash is an overlay whose opacity eases 1 → 0 (pure crossfade,
/// nothing reflows).
class SplashScreen extends StatefulWidget {
  final Widget next;
  const SplashScreen({super.key, required this.next});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1000));
  late final Animation<double> _fade = _c.drive(
      Tween(begin: 1.0, end: 0.0).chain(CurveTween(curve: Curves.easeInOutCubic)));
  bool _show = true;
  bool _fading = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) setState(() => _show = false);
    });
    Timer(const Duration(milliseconds: 2200), _dismiss);
  }

  void _dismiss() {
    if (_fading || !mounted) return;
    _fading = true;
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      widget.next, // the app, laid out underneath from the first frame
      if (_show)
        FadeTransition(
          opacity: _fade,
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness:
                  Brand.dark ? Brightness.light : Brightness.dark,
              systemNavigationBarColor: Colors.transparent,
            ),
            child: Material(
              color: Brand.paper,
              child: GestureDetector(
                onTap: _dismiss, // tap to skip
                child: Center(child: Brand.wordmark(size: 40)),
              ),
            ),
          ),
        ),
    ]);
  }
}
