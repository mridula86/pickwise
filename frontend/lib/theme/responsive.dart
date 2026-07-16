import 'package:flutter/material.dart';

class Breakpoints {
  static const double mobile = 600;
  static const double tablet = 900;
  static const double maxContentWidth = 960;
}

extension Responsive on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;
  bool get isMobile => screenWidth < Breakpoints.mobile;
  bool get isTablet => screenWidth >= Breakpoints.mobile && screenWidth < Breakpoints.tablet;
  bool get isDesktop => screenWidth >= Breakpoints.tablet;
}

/// Centers [child] up to [maxWidth], mirroring the wide-viewport centering
/// formula used across marketing-style sections; falls back to [narrowPadding]
/// below [Breakpoints.tablet].
class ResponsiveCenter extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final double narrowPadding;
  final double verticalPadding;

  const ResponsiveCenter({
    super.key,
    required this.child,
    this.maxWidth = Breakpoints.maxContentWidth,
    this.narrowPadding = 20,
    this.verticalPadding = 48,
  });

  @override
  Widget build(BuildContext context) {
    final width = context.screenWidth;
    final isWide = width >= Breakpoints.tablet;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isWide
            ? ((width - maxWidth) / 2).clamp(0.0, double.infinity)
            : narrowPadding,
        vertical: verticalPadding,
      ),
      child: child,
    );
  }
}
