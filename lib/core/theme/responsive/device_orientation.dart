import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';

/// iPhone과 iPad는 Info.plist에서 각각 지정한다.
/// Android는 분할 화면이나 레터박스로 줄어든 창 대신 물리 화면을 기준으로 한다.
class DeviceOrientationPolicy extends StatefulWidget {
  const DeviceOrientationPolicy({super.key, required this.child});
  final Widget child;

  @override
  State<DeviceOrientationPolicy> createState() =>
      _DeviceOrientationPolicyState();
}

class _DeviceOrientationPolicyState
    extends State<DeviceOrientationPolicy>
    with WidgetsBindingObserver {
  bool? _tablet;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didChangeMetrics() => _sync();

  void _sync() {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final display = View.of(context).display;
    if (display.size.isEmpty) return;
    final tablet =
        display.size.shortestSide / display.devicePixelRatio >=
        Breakpoints.mobile;
    if (tablet == _tablet) return;
    _tablet = tablet;
    SystemChrome.setPreferredOrientations(
      tablet ? const [] : const [DeviceOrientation.portraitUp],
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
