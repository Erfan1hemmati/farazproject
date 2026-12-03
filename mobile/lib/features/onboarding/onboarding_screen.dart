import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/app_logo.dart';
import '../../shared/providers/app_providers.dart';

class _Slide {
  const _Slide({
    required this.title,
    required this.description,
    required this.image,
    required this.accent,
  });
  final String title;
  final String description;
  final String image;
  final Color accent;
}

const _slides = [
  _Slide(
    title: 'آینده شهر، با مشارکت تو',
    description:
        'با فراز در ساخت شهری هوشمندتر، زیباتر و پویاتر نقش داشته باش.',
    image: 'assets/images/1000_00000.jpg',
    accent: BrandColors.electric,
  ),
  _Slide(
    title: 'فرصت‌ها رو کشف کن',
    description:
        'به فرصت‌های شغلی، آموزش‌های کاربردی و دنیایی از ایده‌های تازه دسترسی داشته باش.',
    image: 'assets/images/sd_00000.jpg',
    accent: BrandColors.skyBlue,
  ),
  _Slide(
    title: 'ایده‌هات رو به واقعیت تبدیل کن',
    description:
        'ایده‌هایت را به اشتراک بگذار، با دیگران همکاری کن و در بهبود شهر خودت سهیم باش.',
    image: 'assets/images/100_00000.jpg',
    accent: BrandColors.success,
  ),
];

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await ref.read(onboardingControllerProvider.notifier).complete();
    if (mounted) context.go('/login');
  }

  void _next() {
    if (_index == _slides.length - 1) {
      _finish();
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _prev() {
    if (_index == 0) return;
    _controller.previousPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: BrandColors.deepBackground,
        body: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _controller,
              itemCount: _slides.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, index) =>
                  _OnboardingPage(slide: _slides[index]),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _OnboardingTopBar(onSkip: _finish),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: _OnboardingControls(
                index: _index,
                accent: _slides[_index].accent,
                onPrev: _index == 0 ? null : _prev,
                onNext: _next,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingTopBar extends StatelessWidget {
  const _OnboardingTopBar({required this.onSkip});
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withValues(alpha: 0.52),
              Colors.black.withValues(alpha: 0.12),
              Colors.transparent,
            ],
          ),
        ),
        child: Row(
          children: [
            const _BrandChip(),
            const Spacer(),
            TextButton(
              onPressed: onSkip,
              style: TextButton.styleFrom(
                backgroundColor: Colors.black.withValues(alpha: 0.26),
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: const StadiumBorder(),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
              ),
              child: const Text(
                'رد کردن',
                style: TextStyle(fontFamily: 'Yekan', fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({required this.slide});
  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          flex: 2,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AppImage(url: slide.image),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF03091C).withValues(alpha: 0.42),
                      Colors.transparent,
                      Colors.transparent,
                      BrandColors.deepBackground,
                    ],
                    stops: const [0, 0.2, 0.72, 1],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 1,
          child: ColoredBox(
            color: BrandColors.deepBackground,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 30,
                    height: 3,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                          colors: [slide.accent, BrandColors.blue]),
                      borderRadius: AppRadius.pillR,
                    ),
                  ),
                  const SizedBox(height: 11),
                  Text(
                    slide.title,
                    style: const TextStyle(
                      fontFamily: 'Yekan',
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                      height: 1.4,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    slide.description,
                    style: TextStyle(
                      fontFamily: 'Yekan',
                      fontSize: 13,
                      height: 1.85,
                      color: Colors.white.withValues(alpha: 0.68),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _OnboardingControls extends StatelessWidget {
  const _OnboardingControls({
    required this.index,
    required this.accent,
    required this.onPrev,
    required this.onNext,
  });

  final int index;
  final Color accent;
  final VoidCallback? onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final last = index == _slides.length - 1;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
        decoration: BoxDecoration(
          color: BrandColors.deepBackground.withValues(alpha: 0.98),
          border: Border(
            top: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: List.generate(_slides.length, (i) {
                  final active = i == index;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    margin: const EdgeInsets.only(left: 6),
                    width: active ? 26 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: active
                          ? accent
                          : Colors.white.withValues(alpha: 0.22),
                      borderRadius: AppRadius.pillR,
                    ),
                  );
                }),
              ),
            ),
            Opacity(
              opacity: onPrev == null ? 0.35 : 1,
              child: IconButton(
                onPressed: onPrev,
                icon: const Icon(Icons.arrow_back_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.09),
                  foregroundColor: Colors.white,
                  disabledForegroundColor: Colors.white54,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 126,
              child: GestureDetector(
                onTap: onNext,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 54,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [
                      accent,
                      BrandColors.blue,
                      BrandColors.accentBlue
                    ]),
                    borderRadius: AppRadius.r16,
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.36),
                        blurRadius: 20,
                        offset: const Offset(0, 9),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        last ? 'شروع کنیم' : 'بعدی',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          fontFamily: 'Yekan',
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        last
                            ? Icons.check_rounded
                            : Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 17,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandChip extends StatelessWidget {
  const _BrandChip();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const AppLogo(size: 36),
        const SizedBox(width: 9),
        const Text(
          'فراز',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            fontFamily: 'Yekan',
          ),
        ),
      ],
    );
  }
}
