import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final connectivityStreamProvider = StreamProvider<List<ConnectivityResult>>((ref) {
  return Connectivity().onConnectivityChanged;
});

final isOnlineProvider = Provider<bool>((ref) {
  final status = ref.watch(connectivityStreamProvider).valueOrNull;
  if (status == null) return false;
  return status.any((r) => r != ConnectivityResult.none);
});