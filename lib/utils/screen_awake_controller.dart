import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Keeps the screen awake while at least one media player is actively playing.
class ScreenAwakeController {
  ScreenAwakeController._();

  static int _activePlaybackHolders = 0;
  static bool _isEnabled = false;
  static bool _isSyncing = false;

  static void acquire() {
    _activePlaybackHolders += 1;
    _syncState();
  }

  static void release() {
    if (_activePlaybackHolders > 0) {
      _activePlaybackHolders -= 1;
    }
    _syncState();
  }

  static void _syncState() {
    final shouldEnable = _activePlaybackHolders > 0;
    if (shouldEnable == _isEnabled || _isSyncing) return;

    _isSyncing = true;
    _isEnabled = shouldEnable;

    WakelockPlus.toggle(enable: shouldEnable)
        .catchError((e) {
          debugPrint('Wakelock toggle failed: $e');
        })
        .whenComplete(() {
          _isSyncing = false;
          final currentTarget = _activePlaybackHolders > 0;
          if (currentTarget != _isEnabled) {
            _syncState();
          }
        });
  }
}
