import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:faraz/core/storage/local_store.dart';
import 'package:faraz/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('theme controller persists the selected mode', () async {
    SharedPreferences.setMockInitialValues({'theme_mode': 'light'});
    final store = await LocalStore.create();
    final container = ProviderContainer(
      overrides: [localStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);

    expect(container.read(themeControllerProvider), ThemeMode.light);

    await container
        .read(themeControllerProvider.notifier)
        .setMode(ThemeMode.dark);
    expect(container.read(themeControllerProvider), ThemeMode.dark);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'dark');
  });

  test('onboarding completion is persisted', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await LocalStore.create();
    final container = ProviderContainer(
      overrides: [localStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);

    expect(container.read(onboardingControllerProvider), isFalse);
    await container.read(onboardingControllerProvider.notifier).complete();
    expect(container.read(onboardingControllerProvider), isTrue);
    expect(store.onboardingComplete, isTrue);
  });
}
