import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../utils/app_state.dart';
import '../utils/app_theme.dart';

/// First-login walkthrough. Can be reopened from Home (help icon).
class GuideScreen extends StatefulWidget {
  const GuideScreen({super.key});
  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends State<GuideScreen> {
  final _page = PageController();
  int _i = 0;

  static const _steps = [
    (Icons.contacts_rounded, 'Add trusted contacts',
        'Open Contacts and add family or friends. The first contact gets the SOS call.'),
    (Icons.sos_rounded, 'Use SOS in danger',
        'Tap the red SOS button. It calls your first contact and sends your location by SMS to the others.'),
    (Icons.alt_route_rounded, 'Plan a safer route',
        'Search a place and pick it from the list, or long-press the map. Then compare routes before you start.'),
    (Icons.local_police_rounded, 'Find help nearby',
        'See police stations, hospitals and pharmacies around you, then call or get directions.'),
    (Icons.my_location_rounded, 'Share your location',
        'Open Live Location and tap Share to send where you are.'),
  ];

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  Future<void> _done() async {
    await context.read<AppState>().markGuideSeen();
    if (!mounted) return;
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacementNamed(context, '/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _i == _steps.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: _done, child: const Text('Skip')),
            ),
            Expanded(
              child: PageView.builder(
                controller: _page,
                itemCount: _steps.length,
                onPageChanged: (i) => setState(() => _i = i),
                itemBuilder: (_, i) {
                  final (icon, title, body) = _steps[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.6, end: 1),
                          duration: const Duration(milliseconds: 600),
                          curve: Curves.easeOutBack,
                          builder: (_, v, child) =>
                              Transform.scale(scale: v, child: child),
                          child: Container(
                            width: 150,
                            height: 150,
                            decoration: const BoxDecoration(
                                gradient: AppColors.gradient,
                                shape: BoxShape.circle),
                            child: Icon(icon, size: 72, color: Colors.white),
                          ),
                        ),
                        const SizedBox(height: 32),
                        Text(title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 24, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 12),
                        Text(body,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 15,
                                height: 1.5,
                                color: AppColors.muted)),
                      ],
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _steps.length,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.all(4),
                  width: i == _i ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i == _i ? AppColors.primary : AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: last
                      ? _done
                      : () => _page.nextPage(
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeOutCubic),
                  child: Text(last ? 'Get started' : 'Next'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
