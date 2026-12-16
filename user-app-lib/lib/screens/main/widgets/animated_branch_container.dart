import 'package:flutter/material.dart';

/// Keeps each navigation branch alive while allowing direct, finger-driven
/// horizontal navigation between branches.
class AnimatedBranchContainer extends StatefulWidget {
  const AnimatedBranchContainer({
    super.key,
    required this.currentIndex,
    required this.children,
    required this.onPageChanged,
  });

  final int currentIndex;
  final List<Widget> children;
  final ValueChanged<int> onPageChanged;

  @override
  State<AnimatedBranchContainer> createState() =>
      _AnimatedBranchContainerState();
}

class _AnimatedBranchContainerState extends State<AnimatedBranchContainer>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 300);
  static const Curve _curve = Curves.easeInOutCubic;

  late final AnimationController _controller;
  int _displayedIndex = 0;
  int? _fromIndex;
  int? _toIndex;
  bool _isUserDragging = false;
  bool _isReverting = false;
  double _dragOffset = 0;
  double _dragProgress = 0;

  @override
  void initState() {
    super.initState();
    _displayedIndex = widget.currentIndex;
    _controller = AnimationController(vsync: this, duration: _duration)
      ..addStatusListener(_handleTransitionStatus);
  }

  @override
  void didUpdateWidget(covariant AnimatedBranchContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentIndex == oldWidget.currentIndex ||
        _toIndex == widget.currentIndex) {
      return;
    }

    final fromIndex = _toIndex ?? _displayedIndex;
    _startTransition(fromIndex, widget.currentIndex);
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleTransitionStatus);
    _controller.dispose();
    super.dispose();
  }

  void _startTransition(int from, int to, {double progress = 0}) {
    _controller.stop();
    _isUserDragging = false;
    _isReverting = false;
    _dragOffset = 0;
    _dragProgress = 0;

    if (from == to) {
      setState(() {
        _displayedIndex = to;
        _fromIndex = null;
        _toIndex = null;
      });
      return;
    }

    setState(() {
      _fromIndex = from;
      _toIndex = to;
    });
    _controller.value = progress;
    _controller.animateTo(1, curve: _curve);
  }

  void _handleTransitionStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !_isReverting) {
      return;
    }
    if (status != AnimationStatus.completed &&
        status != AnimationStatus.dismissed) {
      return;
    }

    final target = status == AnimationStatus.completed ? _toIndex : _fromIndex;
    if (target == null || !mounted) return;

    _isReverting = false;
    setState(() {
      _displayedIndex = target;
      _fromIndex = null;
      _toIndex = null;
    });
  }

  void _handleDragStart(DragStartDetails details) {
    if (_fromIndex != null) {
      _controller.stop();
      _fromIndex = null;
      _toIndex = null;
    }
    _isUserDragging = true;
    _dragOffset = 0;
    _dragProgress = 0;
  }

  void _handleDragUpdate(DragUpdateDetails details, double width) {
    if (!_isUserDragging || width <= 0) return;

    _dragOffset += details.delta.dx;
    final direction = _dragOffset < 0 ? 1 : -1;
    final target = _displayedIndex + direction;
    if (target < 0 || target >= widget.children.length) {
      _fromIndex = null;
      _toIndex = null;
      _dragProgress = 0;
    } else {
      _fromIndex = _displayedIndex;
      _toIndex = target;
      _dragProgress = (_dragOffset.abs() / width).clamp(0.0, 1.0);
    }
    setState(() {});
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_isUserDragging) return;
    _isUserDragging = false;
    final target = _toIndex;
    final shouldChange = target != null &&
        (_dragProgress >= 0.25 ||
            details.velocity.pixelsPerSecond.dx.abs() >= 700);

    if (shouldChange) {
      _controller.value = _dragProgress;
      _controller.animateTo(1, curve: _curve);
      widget.onPageChanged(target);
    } else {
      _isReverting = true;
      _controller.animateBack(0, duration: _duration, curve: _curve);
    }
  }

  void _handleDragCancel() {
    if (!_isUserDragging) return;
    _isUserDragging = false;
    _isReverting = true;
    _controller.animateBack(0, duration: _duration, curve: _curve);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: _handleDragStart,
          onHorizontalDragUpdate: (details) =>
              _handleDragUpdate(details, width),
          onHorizontalDragEnd: _handleDragEnd,
          onHorizontalDragCancel: _handleDragCancel,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final from = _fromIndex;
              final to = _toIndex;
              final progress =
                  _isUserDragging ? _dragProgress : _controller.value;
              final direction =
                  from != null && to != null && to > from ? 1.0 : -1.0;

              return Stack(
                fit: StackFit.expand,
                children: [
                  for (var index = 0; index < widget.children.length; index++)
                    if (index == from || index == to)
                      Positioned.fill(
                        child: Transform.translate(
                          offset: Offset(
                            width *
                                (index == from
                                    ? -direction * progress
                                    : direction * (1 - progress)),
                            0,
                          ),
                          child: widget.children[index],
                        ),
                      )
                    else
                      Positioned.fill(
                        child: Offstage(
                          offstage: index != _displayedIndex,
                          child: TickerMode(
                            enabled: from == null && index == _displayedIndex,
                            child: widget.children[index],
                          ),
                        ),
                      ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}
