import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'package:denik_zza/screens2/widgets/zza_scrollable.dart';

/// Single-tree 1-pass layout that fits [top], [middle], and optional [bottom]
/// inside the available viewport without page scrolling whenever [middle] gets
/// at least [minMiddleHeight], and seamlessly lets the outer
/// [SingleChildScrollView] scroll only the excess when space runs tight.
///
/// Because the widget tree never swaps between a fixed [Column] and a
/// [SingleChildScrollView], focused [TextField]s, IME state, and [FormState]
/// are preserved across window resizes, validation errors, and chip expansions.
class AdaptiveFitOrScroll extends StatefulWidget {
  final Widget top;
  final Widget middle;
  final Widget? bottom;

  /// Minimum height reserved for [middle] before the outer page starts scrolling.
  /// Should be derived from typography (e.g. [AppBreakpoints.getListHeight]).
  final double minMiddleHeight;

  /// Controls whether [middle] shrink-wraps ([FlexFit.loose]) or fills all
  /// remaining viewport height ([FlexFit.tight]) when the layout fits.
  final FlexFit middleFit;

  /// Vertical gap between [top], [middle], and [bottom].
  final double spacing;

  /// Padding applied inside the [SingleChildScrollView] so scrolled content is
  /// never clipped below the AppBar or above the bottom edge.
  final EdgeInsetsGeometry padding;

  /// Optional external [ScrollController]. When omitted, an internal controller
  /// is created and disposed automatically (avoiding PrimaryScrollController).
  final ScrollController? controller;

  /// Optional key attached to the underlying [SingleChildScrollView].
  final Key? scrollViewKey;

  /// Keyboard dismiss behavior forwarded to [SingleChildScrollView].
  final ScrollViewKeyboardDismissBehavior keyboardDismissBehavior;

  const AdaptiveFitOrScroll({
    super.key,
    required this.top,
    required this.middle,
    this.bottom,
    required this.minMiddleHeight,
    this.middleFit = FlexFit.loose,
    this.spacing = 0.0,
    this.padding = EdgeInsets.zero,
    this.controller,
    this.scrollViewKey,
    this.keyboardDismissBehavior = ScrollViewKeyboardDismissBehavior.manual,
  });

  @override
  State<AdaptiveFitOrScroll> createState() => _AdaptiveFitOrScrollState();
}

class _AdaptiveFitOrScrollState extends State<AdaptiveFitOrScroll> {
  ScrollController? _internalController;

  ScrollController get _effectiveController =>
      widget.controller ?? (_internalController ??= ScrollController());

  @override
  void didUpdateWidget(AdaptiveFitOrScroll oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == null && widget.controller != null) {
      _internalController?.dispose();
      _internalController = null;
    }
  }

  @override
  void dispose() {
    _internalController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _effectiveController;
    final resolvedPadding = widget.padding.resolve(
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final innerViewportHeight = constraints.maxHeight.isFinite
            ? math.max(0.0, constraints.maxHeight - resolvedPadding.vertical)
            : double.infinity;

        return ZzaScrollable(
          controller: controller,
          child: SingleChildScrollView(
            key: widget.scrollViewKey,
            controller: controller,
            padding: resolvedPadding,
            physics: const ClampingScrollPhysics(),
            keyboardDismissBehavior: widget.keyboardDismissBehavior,
            child: _AdaptiveFitOrScrollLayout(
              viewportHeight: innerViewportHeight,
              minMiddleHeight: widget.minMiddleHeight,
              middleFit: widget.middleFit,
              spacing: widget.spacing,
              children: [
                widget.top,
                widget.middle,
                if (widget.bottom != null) widget.bottom!,
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AdaptiveFitOrScrollParentData
    extends ContainerBoxParentData<RenderBox> {}

class _AdaptiveFitOrScrollLayout extends MultiChildRenderObjectWidget {
  final double viewportHeight;
  final double minMiddleHeight;
  final FlexFit middleFit;
  final double spacing;

  const _AdaptiveFitOrScrollLayout({
    required this.viewportHeight,
    required this.minMiddleHeight,
    required this.middleFit,
    required this.spacing,
    required super.children,
  });

  @override
  _RenderAdaptiveFitOrScrollLayout createRenderObject(BuildContext context) {
    return _RenderAdaptiveFitOrScrollLayout(
      viewportHeight: viewportHeight,
      minMiddleHeight: minMiddleHeight,
      middleFit: middleFit,
      spacing: spacing,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderAdaptiveFitOrScrollLayout renderObject,
  ) {
    renderObject
      ..viewportHeight = viewportHeight
      ..minMiddleHeight = minMiddleHeight
      ..middleFit = middleFit
      ..spacing = spacing;
  }
}

class _RenderAdaptiveFitOrScrollLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _AdaptiveFitOrScrollParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox,
            _AdaptiveFitOrScrollParentData> {
  double _viewportHeight;
  double _minMiddleHeight;
  FlexFit _middleFit;
  double _spacing;

  _RenderAdaptiveFitOrScrollLayout({
    required double viewportHeight,
    required double minMiddleHeight,
    required FlexFit middleFit,
    required double spacing,
  })  : _viewportHeight = viewportHeight,
        _minMiddleHeight = minMiddleHeight,
        _middleFit = middleFit,
        _spacing = spacing;

  set viewportHeight(double value) {
    if (_viewportHeight == value) return;
    _viewportHeight = value;
    markNeedsLayout();
  }

  set minMiddleHeight(double value) {
    if (_minMiddleHeight == value) return;
    _minMiddleHeight = value;
    markNeedsLayout();
  }

  set middleFit(FlexFit value) {
    if (_middleFit == value) return;
    _middleFit = value;
    markNeedsLayout();
  }

  set spacing(double value) {
    if (_spacing == value) return;
    _spacing = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _AdaptiveFitOrScrollParentData) {
      child.parentData = _AdaptiveFitOrScrollParentData();
    }
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final top = firstChild;
    final middle = top != null ? childAfter(top) : null;
    final bottom = middle != null ? childAfter(middle) : null;

    if (top == null || middle == null) {
      size = constraints.smallest;
      return;
    }

    final looseChildConstraints = BoxConstraints(
      minWidth: width,
      maxWidth: width,
      minHeight: 0.0,
      maxHeight: double.infinity,
    );

    top.layout(looseChildConstraints, parentUsesSize: true);
    final topH = top.size.height;

    double bottomH = 0.0;
    if (bottom != null) {
      bottom.layout(looseChildConstraints, parentUsesSize: true);
      bottomH = bottom.size.height;
    }

    final hasBottom = bottom != null;
    final totalGap = hasBottom ? _spacing * 2.0 : _spacing;
    final safeViewportH = _viewportHeight.isFinite
        ? math.max(0.0, _viewportHeight)
        : double.infinity;
    final safeMinMiddle = math.max(0.0, _minMiddleHeight);

    final availableForMiddle = safeViewportH.isFinite
        ? (safeViewportH - topH - bottomH - totalGap)
        : safeMinMiddle;
    final fitsInViewport =
        safeViewportH.isFinite && availableForMiddle >= safeMinMiddle;
    final allocatedMiddleMaxH =
        fitsInViewport ? math.max(0.0, availableForMiddle) : safeMinMiddle;

    final BoxConstraints middleConstraints = _middleFit == FlexFit.tight
        ? BoxConstraints.tightFor(width: width, height: allocatedMiddleMaxH)
        : BoxConstraints(
            minWidth: width,
            maxWidth: width,
            minHeight: 0.0,
            maxHeight: allocatedMiddleMaxH,
          );

    middle.layout(middleConstraints, parentUsesSize: true);
    final middleH = middle.size.height;

    (top.parentData! as _AdaptiveFitOrScrollParentData).offset = Offset.zero;
    (middle.parentData! as _AdaptiveFitOrScrollParentData).offset =
        Offset(0.0, topH + _spacing);

    double totalH;
    if (_middleFit == FlexFit.tight && fitsInViewport) {
      totalH = safeViewportH;
      if (bottom != null) {
        (bottom.parentData! as _AdaptiveFitOrScrollParentData).offset =
            Offset(0.0, math.max(topH + _spacing + middleH, totalH - bottomH));
      }
    } else {
      final rawTotalH =
          topH + _spacing + middleH + (hasBottom ? _spacing + bottomH : 0.0);
      totalH = (fitsInViewport && rawTotalH <= safeViewportH + 1e-9)
          ? math.min(rawTotalH, safeViewportH)
          : rawTotalH;
      if (bottom != null) {
        (bottom.parentData! as _AdaptiveFitOrScrollParentData).offset =
            Offset(0.0, topH + _spacing + middleH + _spacing);
      }
    }

    size = constraints.constrain(Size(width, totalH));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }
}
