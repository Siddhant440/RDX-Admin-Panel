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

class _AnimatedBranchContainerState extends State<AnimatedBranchContainer> {
  static const Duration _duration = Duration(milliseconds: 300);
  static const Curve _curve = Curves.easeInOutCubic;

  late final PageController _controller;
  bool _isUserDragging = false;

  @override
  void initState() {
    super.initState();
    _controller = PageController(
      initialPage: widget.currentIndex,
      keepPage: false,
    );
  }

  @override
  void didUpdateWidget(covariant AnimatedBranchContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentIndex == oldWidget.currentIndex ||
        _isUserDragging ||
        !_controller.hasClients) {
      return;
    }

    final currentPage = _controller.page;
    if (currentPage != null && currentPage.round() == widget.currentIndex) {
      return;
    }

    _controller.animateToPage(
      widget.currentIndex,
      duration: _duration,
      curve: _curve,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;

    if (notification is ScrollStartNotification) {
      _isUserDragging = notification.dragDetails != null;
    } else if (notification is ScrollEndNotification) {
      _isUserDragging = false;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: PageView(
        controller: _controller,
        onPageChanged: (index) {
          if (index != widget.currentIndex) {
            widget.onPageChanged(index);
          }
        },
        children: widget.children,
      ),
    );
  }
}
