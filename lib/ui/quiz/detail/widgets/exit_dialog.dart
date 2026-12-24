import 'package:flutter/material.dart';
import 'package:quiz_monster/ui/common/widgets/dialog/base_confirm_dialog.dart';

/// 게임과 결과 화면에서 종료 확인을 현재 경로 위에 표시한다.
/// 별도 경로를 열면 AdaptiveBanner가 화면 이탈로 판단해 광고를 해제한다.
class GameExitScope extends StatefulWidget {
  final Widget Function(VoidCallback requestExit) builder;
  final VoidCallback onConfirm;
  final VoidCallback? onOpen;
  final VoidCallback? onCancel;
  final bool Function()? canOpen;
  final bool _fromResult;

  const GameExitScope({
    super.key,
    required this.builder,
    required this.onConfirm,
    this.onOpen,
    this.onCancel,
  }) : canOpen = null,
       _fromResult = false;

  const GameExitScope.result({
    super.key,
    required this.builder,
    required this.onConfirm,
    required this.canOpen,
  }) : onOpen = null,
       onCancel = null,
       _fromResult = true;

  @override
  State<GameExitScope> createState() => _GameExitScopeState();
}

class _GameExitScopeState extends State<GameExitScope> {
  final _portal = OverlayPortalController();
  bool _leaving = false;

  void _open() {
    if (_leaving ||
        _portal.isShowing ||
        widget.canOpen?.call() == false ||
        ModalRoute.isCurrentOf(context) != true) {
      return;
    }
    widget.onOpen?.call();
    setState(_portal.show);
  }

  void _cancel() {
    if (!_portal.isShowing || _leaving) return;
    setState(_portal.hide);
    widget.onCancel?.call();
  }

  void _confirm() {
    if (!_portal.isShowing ||
        _leaving ||
        ModalRoute.isCurrentOf(context) != true) {
      return;
    }
    _leaving = true;
    _portal.hide();
    widget.onConfirm();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || ModalRoute.isCurrentOf(context) != true) return;
        _portal.isShowing ? _cancel() : _open();
      },
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (_) => Stack(
          fit: StackFit.expand,
          children: [
            const ModalBarrier(
              dismissible: false,
              color: Colors.black54,
            ),
            FocusScope(
              autofocus: true,
              child: BaseConfirmDialog(
                title: widget._fromResult ? '홈으로' : '게임 종료',
                content: widget._fromResult
                    ? '퀴즈 결과를 닫고 홈으로 이동할까요?'
                    : '게임을 종료하시겠습니까?',
                confirmLabel: widget._fromResult ? '홈으로' : '종료하기',
                onTapConfirm: _confirm,
                cancelLabel: widget._fromResult ? '취소' : '게임 계속하기',
                onTapCancel: _cancel,
              ),
            ),
          ],
        ),
        child: ExcludeFocus(
          excluding: _portal.isShowing,
          child: widget.builder(_open),
        ),
      ),
    );
  }
}
