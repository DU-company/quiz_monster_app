import 'package:flutter/widgets.dart';

/// 앱과 현재 경로가 모두 활성화된 경우에만 게임을 진행한다.
mixin GameVisibility<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  ModalRoute<dynamic>? _route;
  bool _foreground = true;
  bool _active = true;
  bool _dialog = false;

  bool get gameActive => _active && (_route?.isCurrent ?? true);

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    _foreground =
        binding.lifecycleState == null ||
        binding.lifecycleState == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    _syncVisibility();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (_foreground == foreground) return;
    _foreground = foreground;
    _syncVisibility();
    setState(() {});
  }

  Future<void> withGamePaused(Future<void> Function() show) async {
    if (!gameActive) return;
    _dialog = true;
    _syncVisibility();
    try {
      await show();
    } finally {
      _dialog = false;
      if (mounted) _syncVisibility();
    }
  }

  void _syncVisibility() {
    final active =
        _foreground && !_dialog && (_route?.isCurrent ?? true);
    if (_active == active) return;
    _active = active;
    onGameActivityChanged(active);
  }

  void onGameActivityChanged(bool active);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
