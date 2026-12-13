import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../utils/app_state.dart';
import '../utils/app_theme.dart';
import '../utils/permission_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600));
  late final AnimationController _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400))
    ..repeat();

  late final Animation<double> _logoScale = CurvedAnimation(
      parent: _intro, curve: const Interval(0.0, 0.6, curve: Curves.elasticOut));
  late final Animation<double> _textFade = CurvedAnimation(
      parent: _intro, curve: const Interval(0.5, 1.0, curve: Curves.easeOut));
  late final Animation<Offset> _textSlide =
      Tween<Offset>(begin: const Offset(0, 0.4), end: Offset.zero).animate(
          CurvedAnimation(
              parent: _intro,
              curve: const Interval(0.5, 1.0, curve: Curves.easeOut)));

  String _status = 'Getting things ready...';

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    _intro.forward();
    final appState = context.read<AppState>();

    // Ask for ALL permissions while the animation is playing.
    final perms = Future.delayed(const Duration(milliseconds: 1600))
        .then((_) async {
      if (mounted) setState(() => _status = 'Please allow permissions to stay protected');
      await PermissionService.requestAll();
      if (mounted) setState(() => _status = 'All set!');
    });

    await Future.wait([
      appState.init(),
      perms,
      Future.delayed(const Duration(milliseconds: 3200)),
    ]);

    final guide =
        appState.currentUser != null && await appState.needsGuide();
    if (!mounted) return;
    Navigator.pushReplacementNamed(
      context,
      appState.currentUser == null ? '/login' : (guide ? '/guide' : '/home'),
    );
  }

  @override
  void dispose() {
    _intro.dispose();
    _pulse.dispose();
    super.dispose();
  }

  Widget _ring(double phase) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (_, __) {
        final t = (_pulse.value + phase) % 1.0;
        final size = 130 + 190 * t;
        return Opacity(
          opacity: (1 - t) * 0.5,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(gradient: AppColors.gradient),
          child: SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 2),
                SizedBox(
                  height: 340,
                  width: 340,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      _ring(0.0),
                      _ring(0.33),
                      _ring(0.66),
                      ScaleTransition(
                        scale: _logoScale,
                        child: Container(
                          height: 130,
                          width: 130,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.25),
                                blurRadius: 30,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: const Stack(
                            alignment: Alignment.center,
                            children: [
                              Icon(Icons.shield,
                                  size: 84, color: AppColors.primary),
                              Padding(
                                padding: EdgeInsets.only(bottom: 4),
                                child: Icon(Icons.female,
                                    size: 42, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                FadeTransition(
                  opacity: _textFade,
                  child: SlideTransition(
                    position: _textSlide,
                    child: const Column(
                      children: [
                        Text(
                          'Women Safety',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          "You're never alone.\nHelp is one tap away.",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Colors.white70, fontSize: 15, height: 1.4),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(flex: 2),
                SizedBox(
                  width: 150,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: const LinearProgressIndicator(
                      minHeight: 4,
                      color: Colors.white,
                      backgroundColor: Colors.white24,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    _status,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ),
                const SizedBox(height: 36),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
