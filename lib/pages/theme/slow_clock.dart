import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:onexray/pages/theme/motion.dart';
import 'package:onexray/pages/theme/style.dart';

/// Seconds that advance in coarse steps while the page is visible, so slow
/// decorations do not repaint at the display rate.
mixin SlowClock<T extends StatefulWidget> on State<T> {
  final seconds = ValueNotifier<double>(0);
  Timer? _timer;
  bool? _material;

  bool get moving => true;

  static bool get _hidden => switch (WidgetsBinding.instance.lifecycleState) {
    AppLifecycleState.hidden ||
    AppLifecycleState.paused ||
    AppLifecycleState.detached => true,
    _ => false,
  };

  void _sync() {
    final material = AppStyle.current.material;
    final run =
        moving &&
        TickerMode.valuesOf(context).enabled &&
        !AppMotion.reducedOf(context);
    if (!run || material != _material) {
      _timer?.cancel();
      _timer = null;
    }
    _material = material;
    if (!run) return;
    // Matrix dots move in steps; the smooth design needs more frames.
    final step = Duration(milliseconds: material ? 40 : 100);
    _timer ??= Timer.periodic(step, (_) {
      if (!_hidden) seconds.value += step.inMilliseconds / 1000;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _timer?.cancel();
    seconds.dispose();
    super.dispose();
  }
}
