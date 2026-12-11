import 'dart:ui' show DisplayFeatureType;

import 'package:flutter/widgets.dart';

/// Material 3 window size classes, used to pick layouts.
///
/// compact  < 600  phones in portrait, folded foldables
/// medium   < 840  big phones in landscape, small tablets, unfolded book-style foldables
/// expanded < 1200 tablets in landscape
/// large    ≥ 1200 large tablets
enum WindowClass {
  compact,
  medium,
  expanded,
  large;

  static WindowClass forWidth(double width) {
    if (width < 600) return compact;
    if (width < 840) return medium;
    if (width < 1200) return expanded;
    return large;
  }

  bool get isCompact => this == compact;
  bool get isAtLeastMedium => index >= medium.index;
  bool get isAtLeastExpanded => index >= expanded.index;
}

extension LayoutContextX on BuildContext {
  Size get screenSize => MediaQuery.sizeOf(this);

  WindowClass get windowClass => WindowClass.forWidth(MediaQuery.sizeOf(this).width);

  /// Horizontal page margin that grows with the window.
  double get gutter => switch (windowClass) {
        WindowClass.compact => 20,
        WindowClass.medium => 32,
        WindowClass.expanded => 40,
        WindowClass.large => 56,
      };

  /// Multiplier for display type, so headlines feel as big on a tablet as on a phone.
  double get displayScale => switch (windowClass) {
        WindowClass.compact => 1.0,
        WindowClass.medium => 1.15,
        WindowClass.expanded => 1.25,
        WindowClass.large => 1.35,
      };

  /// The vertical hinge or fold of a foldable, if the screen is split by one.
  ///
  /// Returns the hinge rect in global coordinates when it runs top-to-bottom
  /// (book posture), so two-pane layouts can keep content off the fold.
  Rect? get verticalHinge {
    for (final feature in MediaQuery.displayFeaturesOf(this)) {
      final isSeparator =
          feature.type == DisplayFeatureType.hinge || feature.type == DisplayFeatureType.fold;
      if (isSeparator && feature.bounds.height >= MediaQuery.sizeOf(this).height * 0.9) {
        return feature.bounds;
      }
    }
    return null;
  }
}

/// Caps content width on large screens and centres it.
class MaxWidth extends StatelessWidget {
  const MaxWidth({super.key, required this.child, this.maxWidth = 1120, this.alignment = Alignment.topCenter});

  final Widget child;
  final double maxWidth;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => Align(
        alignment: alignment,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      );
}

/// Lays out [start] and [end] side by side, splitting exactly at a foldable's
/// hinge when there is one, otherwise at [ratio].
class TwoPane extends StatefulWidget {
  const TwoPane({
    super.key,
    required this.start,
    required this.end,
    this.ratio = 0.5,
    this.gap = 0,
  });

  final Widget start;
  final Widget end;
  final double ratio;
  final double gap;

  @override
  State<TwoPane> createState() => _TwoPaneState();
}

class _TwoPaneState extends State<TwoPane> {
  /// Global x of this widget, measured after layout so the split can line up
  /// with the hinge even when a navigation rail sits to the left.
  double _originX = 0;

  void _measure(Duration _) {
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final x = box.localToGlobal(Offset.zero).dx;
    if ((x - _originX).abs() > 0.5) setState(() => _originX = x);
  }

  @override
  Widget build(BuildContext context) {
    final hinge = context.verticalHinge;
    if (hinge != null) WidgetsBinding.instance.addPostFrameCallback(_measure);
    return LayoutBuilder(builder: (context, constraints) {
      var startWidth = constraints.maxWidth * widget.ratio - widget.gap / 2;
      var gapWidth = widget.gap;
      if (hinge != null) {
        final hingeLeft = hinge.left - _originX;
        if (hingeLeft > 0 && hingeLeft < constraints.maxWidth) {
          startWidth = hingeLeft;
          gapWidth = hinge.width;
        }
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: startWidth, child: widget.start),
          SizedBox(width: gapWidth),
          Expanded(child: widget.end),
        ],
      );
    });
  }
}
