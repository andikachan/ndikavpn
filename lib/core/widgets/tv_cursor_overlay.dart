import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

/// On-screen virtual mouse cursor driven by an Android TV remote (D-pad).
///
/// Mounted inside [CupertinoApp.builder] so the pointer floats above every
/// route, modal sheet, action sheet, and dialog.
class TvCursorOverlay extends StatefulWidget {
  final bool enabled;
  final Widget child;

  const TvCursorOverlay({
    super.key,
    required this.enabled,
    required this.child,
  });

  @override
  State<TvCursorOverlay> createState() => _TvCursorOverlayState();
}

class _TvCursorOverlayState extends State<TvCursorOverlay> {
  static const int _cursorPointer = 999;
  static const int _cursorDevice = 999;
  static const Duration _tickInterval = Duration(milliseconds: 16);
  static const Duration _clickDuration = Duration(milliseconds: 55);
  static const Duration _hintDuration = Duration(seconds: 5);

  static const Set<LogicalKeyboardKey> _directionKeys = <LogicalKeyboardKey>{
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
  };

  static const Set<LogicalKeyboardKey> _selectKeys = <LogicalKeyboardKey>{
    LogicalKeyboardKey.select,
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.gameButtonA,
    LogicalKeyboardKey.space,
  };

  static const Set<LogicalKeyboardKey> _pageUpKeys = <LogicalKeyboardKey>{
    LogicalKeyboardKey.pageUp,
    LogicalKeyboardKey.channelUp,
  };

  static const Set<LogicalKeyboardKey> _pageDownKeys = <LogicalKeyboardKey>{
    LogicalKeyboardKey.pageDown,
    LogicalKeyboardKey.channelDown,
  };

  final Stopwatch _clock = Stopwatch();
  final Set<LogicalKeyboardKey> _held = <LogicalKeyboardKey>{};

  Offset? _pos;
  Size _viewport = Size.zero;
  Timer? _moveTimer;
  Timer? _clickTimer;
  Timer? _hintTimer;
  DateTime? _holdStart;
  bool _deviceAdded = false;
  bool _clicking = false;
  bool _showHint = false;
  bool _keyboardOpen = false;

  @override
  void initState() {
    super.initState();
    _clock.start();
    HardwareKeyboard.instance.addHandler(_handleKey);
    if (widget.enabled) {
      _activateCursor();
    }
  }

  @override
  void didUpdateWidget(covariant TvCursorOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !oldWidget.enabled) {
      _activateCursor();
    } else if (!widget.enabled && oldWidget.enabled) {
      _deactivateCursor();
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKey);
    _stopTimers();
    _removeMouseDevice();
    super.dispose();
  }

  void _activateCursor() {
    _showHint = true;
    _hintTimer?.cancel();
    _hintTimer = Timer(_hintDuration, () {
      if (mounted) {
        setState(() => _showHint = false);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.enabled) return;
      _ensurePosition();
      _ensureMouseDevice();
      setState(() {});
    });
  }

  void _deactivateCursor() {
    _held.clear();
    _holdStart = null;
    _clicking = false;
    _showHint = false;
    _stopTimers();
    _removeMouseDevice();
  }

  void _stopTimers() {
    _moveTimer?.cancel();
    _moveTimer = null;
    _clickTimer?.cancel();
    _clickTimer = null;
    _hintTimer?.cancel();
    _hintTimer = null;
  }

  void _ensurePosition() {
    if (_pos == null && _viewport.width > 0 && _viewport.height > 0) {
      _pos = Offset(_viewport.width / 2, _viewport.height / 2);
    }
  }

  void _ensureMouseDevice() {
    if (_deviceAdded || _pos == null) return;
    _deviceAdded = true;
    GestureBinding.instance.handlePointerEvent(
      PointerAddedEvent(
        timeStamp: _clock.elapsed,
        pointer: _cursorPointer,
        device: _cursorDevice,
        kind: PointerDeviceKind.mouse,
        position: _pos!,
      ),
    );
  }

  void _removeMouseDevice() {
    if (!_deviceAdded) return;
    _deviceAdded = false;
    final p = _pos ?? Offset.zero;
    GestureBinding.instance.handlePointerEvent(
      PointerRemovedEvent(
        timeStamp: _clock.elapsed,
        pointer: _cursorPointer,
        device: _cursorDevice,
        kind: PointerDeviceKind.mouse,
        position: p,
      ),
    );
  }

  bool get _isSoftKeyboardOpen => _keyboardOpen;

  bool _handleKey(KeyEvent event) {
    if (!widget.enabled || !mounted) return false;
    if (_isSoftKeyboardOpen) {
      if (_held.isNotEmpty) {
        _held.clear();
        _moveTimer?.cancel();
        _moveTimer = null;
      }
      return false;
    }

    final key = event.logicalKey;

    if (_directionKeys.contains(key)) {
      if (event is KeyDownEvent) {
        final wasEmpty = _held.isEmpty;
        _held.add(key);
        if (wasEmpty) {
          _holdStart = DateTime.now();
          _stepCursor(immediate: true);
          _moveTimer?.cancel();
          _moveTimer = Timer.periodic(_tickInterval, (_) => _stepCursor());
        }
      } else if (event is KeyUpEvent) {
        _held.remove(key);
        if (_held.isEmpty) {
          _holdStart = null;
          _moveTimer?.cancel();
          _moveTimer = null;
        }
      }
      return true;
    }

    if (_selectKeys.contains(key)) {
      if (event is KeyDownEvent) {
        _performClick();
      }
      return true;
    }

    if (_pageUpKeys.contains(key)) {
      if (event is KeyDownEvent || event is KeyRepeatEvent) {
        _emitScroll(-260);
      }
      return true;
    }

    if (_pageDownKeys.contains(key)) {
      if (event is KeyDownEvent || event is KeyRepeatEvent) {
        _emitScroll(260);
      }
      return true;
    }

    return false;
  }

  void _stepCursor({bool immediate = false}) {
    if (!mounted || !widget.enabled || _held.isEmpty) return;
    _ensurePosition();
    if (_pos == null || _viewport.width <= 0 || _viewport.height <= 0) return;
    _ensureMouseDevice();

    double dx = 0;
    double dy = 0;
    if (_held.contains(LogicalKeyboardKey.arrowLeft)) dx -= 1;
    if (_held.contains(LogicalKeyboardKey.arrowRight)) dx += 1;
    if (_held.contains(LogicalKeyboardKey.arrowUp)) dy -= 1;
    if (_held.contains(LogicalKeyboardKey.arrowDown)) dy += 1;
    if (dx == 0 && dy == 0) return;

    final len = math.sqrt(dx * dx + dy * dy);
    dx /= len;
    dy /= len;

    double speed;
    if (immediate || _holdStart == null) {
      speed = 10.0;
    } else {
      final elapsedMs = DateTime.now().difference(_holdStart!).inMilliseconds;
      // Smooth ramp from fine positioning (8 px) to fast sweep (24 px).
      final ramp = ((elapsedMs - 140) / 520.0).clamp(0.0, 1.0);
      speed = 8.0 + (16.0 * ramp * ramp);
    }

    final current = _pos!;
    final nextX = (current.dx + dx * speed).clamp(4.0, _viewport.width - 4.0);
    final nextY = (current.dy + dy * speed).clamp(4.0, _viewport.height - 4.0);
    final next = Offset(nextX, nextY);
    final delta = next - current;

    if (delta.dx != 0 || delta.dy != 0) {
      setState(() => _pos = next);
      GestureBinding.instance.handlePointerEvent(
        PointerHoverEvent(
          timeStamp: _clock.elapsed,
          pointer: _cursorPointer,
          device: _cursorDevice,
          kind: PointerDeviceKind.mouse,
          position: next,
          delta: delta,
        ),
      );
    }

    // Auto-scroll when pushing against the top or bottom edge of the screen.
    final edgeBand = math.max(56.0, _viewport.height * 0.10);
    if (dy < 0 && next.dy <= edgeBand) {
      _emitScroll(-(14.0 + speed * 0.65));
    } else if (dy > 0 && next.dy >= _viewport.height - edgeBand) {
      _emitScroll(14.0 + speed * 0.65);
    }
  }

  void _emitScroll(double deltaY) {
    _ensurePosition();
    if (_pos == null) return;
    _ensureMouseDevice();
    GestureBinding.instance.handlePointerEvent(
      PointerScrollEvent(
        timeStamp: _clock.elapsed,
        device: _cursorDevice,
        kind: PointerDeviceKind.mouse,
        position: _pos!,
        scrollDelta: Offset(0, deltaY),
      ),
    );
  }

  void _performClick() {
    _ensurePosition();
    if (_pos == null) return;
    _ensureMouseDevice();
    final target = _pos!;

    if (mounted) {
      setState(() => _clicking = true);
    }
    _clickTimer?.cancel();

    GestureBinding.instance.handlePointerEvent(
      PointerDownEvent(
        timeStamp: _clock.elapsed,
        pointer: _cursorPointer,
        device: _cursorDevice,
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryMouseButton,
        position: target,
      ),
    );

    _clickTimer = Timer(_clickDuration, () {
      GestureBinding.instance.handlePointerEvent(
        PointerUpEvent(
          timeStamp: _clock.elapsed,
          pointer: _cursorPointer,
          device: _cursorDevice,
          kind: PointerDeviceKind.mouse,
          position: target,
        ),
      );
      if (mounted) {
        setState(() => _clicking = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    _keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    _viewport = size;
    if (widget.enabled && size.width > 0 && size.height > 0) {
      _pos ??= Offset(size.width / 2, size.height / 2);
      if (_pos!.dx > size.width - 4 || _pos!.dy > size.height - 4) {
        _pos = Offset(
          _pos!.dx.clamp(4.0, size.width - 4.0),
          _pos!.dy.clamp(4.0, size.height - 4.0),
        );
      }
    }

    if (!widget.enabled) {
      return widget.child;
    }

    final accent = CupertinoTheme.of(context).primaryColor;
    final pos = _pos ?? Offset(size.width / 2, size.height / 2);

    return Stack(
      children: <Widget>[
        widget.child,
        if (_showHint)
          Positioned(
            top: math.max(18.0, MediaQuery.paddingOf(context).top + 10.0),
            left: 16,
            right: 16,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xCC1C1917),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: const Color(0x40FFFFFF),
                      width: 0.8,
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        CupertinoIcons.tv,
                        size: 14,
                        color: CupertinoColors.white,
                      ),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Kursor TV aktif • D-pad gerak • OK klik • Tahan ▲/▼ gulir',
                          style: TextStyle(
                            color: CupertinoColors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            decoration: TextDecoration.none,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          left: pos.dx - 18,
          top: pos.dy - 18,
          child: IgnorePointer(
            child: AnimatedScale(
              scale: _clicking ? 0.88 : 1.0,
              duration: const Duration(milliseconds: 70),
              child: SizedBox(
                width: 44,
                height: 44,
                child: CustomPaint(
                  painter: _TvCursorPainter(
                    accent: accent,
                    clicking: _clicking,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TvCursorPainter extends CustomPainter {
  final Color accent;
  final bool clicking;

  const _TvCursorPainter({
    required this.accent,
    required this.clicking,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Tip sits at (18, 18) inside the 44x44 box so the click ring stays centered.
    const tip = Offset(18, 18);

    if (clicking) {
      final ripplePaint = Paint()
        ..color = accent.withValues(alpha: 0.35)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(tip, 16, ripplePaint);

      final ringPaint = Paint()
        ..color = CupertinoColors.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8;
      canvas.drawCircle(tip, 16, ringPaint);
    }

    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tip.dx, tip.dy + 20)
      ..lineTo(tip.dx + 5.2, tip.dy + 15.2)
      ..lineTo(tip.dx + 9.2, tip.dy + 22.8)
      ..lineTo(tip.dx + 12.6, tip.dy + 21.1)
      ..lineTo(tip.dx + 8.6, tip.dy + 13.5)
      ..lineTo(tip.dx + 14.8, tip.dy + 13.5)
      ..close();

    // Soft outer shadow for legibility on both light and dark Liquid Glass cards.
    canvas.drawPath(
      path.shift(const Offset(0.8, 1.4)),
      Paint()
        ..color = const Color(0x88000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );

    // Accent fill with crisp white stroke.
    canvas.drawPath(
      path,
      Paint()
        ..color = accent
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = CupertinoColors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _TvCursorPainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.clicking != clicking;
}
