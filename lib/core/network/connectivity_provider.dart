import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final connectivityStreamProvider =
    StreamProvider<List<ConnectivityResult>>((ref) async* {
  final connectivity = Connectivity();
  try {
    final initial = await connectivity.checkConnectivity();
    yield initial;
  } catch (_) {
    // Ignore if platform channel is unavailable
  }
  yield* connectivity.onConnectivityChanged;
});

final isOnlineProvider = Provider<bool>((ref) {
  final asyncStatus = ref.watch(connectivityStreamProvider);
  final status = asyncStatus.asData?.value;
  if (status == null) return true;
  return status.any((r) => r != ConnectivityResult.none);
});