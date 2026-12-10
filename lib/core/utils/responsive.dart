import 'package:flutter/material.dart';

extension MediaQueryContextExt on BuildContext {
  Size get screenSize => MediaQuery.sizeOf(this);
  double get screenWidth => screenSize.width;
  double get screenHeight => screenSize.height;
  Orientation get screenOrientation => MediaQuery.orientationOf(this);
  EdgeInsets get safePadding => MediaQuery.paddingOf(this);
  double get keyboardInset => MediaQuery.viewInsetsOf(this).bottom;

  bool get isCompact => screenWidth < 600;
  bool get isMedium => screenWidth >= 600 && screenWidth < 900;
  bool get isExpanded => screenWidth >= 900;
  bool get isLandscape => screenOrientation == Orientation.landscape;

  /// Fractional width helper bounded by optional [min] and [max].
  double wp(double fraction, {double? min, double? max}) {
    final val = screenWidth * fraction;
    if (min != null && val < min) return min;
    if (max != null && val > max) return max;
    return val;
  }

  /// Fractional height helper bounded by optional [min] and [max].
  double hp(double fraction, {double? min, double? max}) {
    final val = screenHeight * fraction;
    if (min != null && val < min) return min;
    if (max != null && val > max) return max;
    return val;
  }

  double get horizontalPadding {
    if (isExpanded) return 32;
    if (isMedium) return 24;
    return 16;
  }

  EdgeInsets get pagePadding => EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: hp(0.015, min: 10, max: 20),
      );

  int gridColumns({int compact = 2, int medium = 3, int expanded = 4}) {
    if (isExpanded) return expanded;
    if (isMedium) return medium;
    return compact;
  }

  double get contentMaxWidth {
    if (isExpanded) return 960;
    if (isMedium) return 720;
    return screenWidth;
  }

  /// Non-zero anchor Rect required by iOS/iPadOS UIActivityViewController share sheets.
  Rect get sharePositionOrigin {
    final renderObj = findRenderObject();
    if (renderObj is RenderBox &&
        renderObj.hasSize &&
        renderObj.size.width > 0 &&
        renderObj.size.height > 0) {
      return renderObj.localToGlobal(Offset.zero) & renderObj.size;
    }
    return Rect.fromCenter(
      center: screenSize.center(Offset.zero),
      width: 10,
      height: 10,
    );
  }
}

/// Centers content on medium/expanded viewports using MediaQuery dimensions.
class ResponsiveConstrained extends StatelessWidget {
  final Widget child;
  final double? maxWidth;

  const ResponsiveConstrained({
    super.key,
    required this.child,
    this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveMax = maxWidth ?? context.contentMaxWidth;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: effectiveMax),
        child: child,
      ),
    );
  }
}
