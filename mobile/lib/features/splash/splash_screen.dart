import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/backgrounds.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ImmersiveBackground(
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 3),
              const AnimatedLogo(size: 92),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Text(
                  'از اندیشه تا آینده، با توان مردم',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Yekan',
                    fontSize: 14,
                    height: 1.8,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
              ),
              const Spacer(flex: 4),
              SizedBox(
                width: 120,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: const LinearProgressIndicator(
                    minHeight: 3,
                    backgroundColor: Color(0x22FFFFFF),
                    valueColor:
                        AlwaysStoppedAnimation<Color>(BrandColors.electric),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'FARAZ  •  SMART CITY PLATFORM',
                style: TextStyle(
                  fontFamily: 'Yekan',
                  fontSize: 8.5,
                  letterSpacing: 2.4,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.35),
                ),
              ),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }
}
