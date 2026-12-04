import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';
import 'app_providers.dart';

/// Active publicly trackable buses and their route geometry.
final busLiveProvider = FutureProvider.autoDispose<LiveBusData>((ref) {
  return ref.watch(catalogRepositoryProvider).liveBuses();
});
