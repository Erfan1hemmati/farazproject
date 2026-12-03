import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';
import 'app_providers.dart';

final homeFeedProvider = FutureProvider.autoDispose<HomeFeedModel>((ref) async {
  return ref.watch(catalogRepositoryProvider).homeFeed();
});

final unreadCountProvider = FutureProvider.autoDispose<int>((ref) async {
  try {
    final list = await ref.watch(catalogRepositoryProvider).notifications();
    return list.where((n) => !n.read).length;
  } catch (_) {
    return 0;
  }
});
