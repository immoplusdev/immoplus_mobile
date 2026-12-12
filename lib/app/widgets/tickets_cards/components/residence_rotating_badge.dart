import 'dart:async';

import 'package:flutter/material.dart';

/// Affiche le préavis et la réduction dans le même emplacement sur la photo.
class ResidenceRotatingBadge extends StatefulWidget {
  const ResidenceRotatingBadge({
    super.key,
    this.noticeBadge,
    this.discountBadge,
  });

  final Widget? noticeBadge;
  final Widget? discountBadge;

  @override
  State<ResidenceRotatingBadge> createState() => _ResidenceRotatingBadgeState();
}

class _ResidenceRotatingBadgeState extends State<ResidenceRotatingBadge> {
  Timer? _timer;
  bool _showNotice = true;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant ResidenceRotatingBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.noticeBadge == null) != (widget.noticeBadge == null) ||
        (oldWidget.discountBadge == null) != (widget.discountBadge == null)) {
      _showNotice = true;
      _startTimer();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (widget.noticeBadge != null && widget.discountBadge != null) {
      _timer = Timer.periodic(const Duration(seconds: 4), (_) {
        if (mounted) setState(() => _showNotice = !_showNotice);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showNotice = widget.noticeBadge != null &&
        (widget.discountBadge == null || _showNotice);
    final badge = showNotice ? widget.noticeBadge : widget.discountBadge;
    if (badge == null) return const SizedBox.shrink();

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.25),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: KeyedSubtree(
        key: ValueKey(showNotice ? 'notice' : 'discount'),
        child: badge,
      ),
    );
  }
}
