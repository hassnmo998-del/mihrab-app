import 'package:flutter/material.dart';

/// أدوات التجاوب الموحّدة لمنصة محراب:
/// - على الهواتف (< 600px / < 680px): تحافظ تماماً على التخطيط العمودي المعتمد بلا أي تغيير.
/// - على الشاشات الكبيرة (ويندوز / اللابتوب / التابلت): تحوّل القوائم الطولية إلى شبكات
///   متوازنة (عمودين أو ثلاثة) مع توسيط مريح يمنع تمدّد البطاقات على عرض الشاشة.
class MihrabResponsive {
  MihrabResponsive._();

  /// نقطة الانتقال بين الهاتف وسطح المكتب/الشاشة الواسعة.
  static const double compactBreakpoint = 600;

  static bool isCompact(BuildContext context) =>
      MediaQuery.sizeOf(context).width < compactBreakpoint;

  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= compactBreakpoint;

  /// حساب عدد الأعمدة الأمثل حسب العرض المتاح فعلياً داخل الـ LayoutBuilder.
  static int columnsFor(
    double availableWidth, {
    double twoColAt = 680,
    double threeColAt = 1040,
    int maxColumns = 3,
  }) {
    if (maxColumns <= 1 || availableWidth < twoColAt) return 1;
    if (maxColumns >= 3 && availableWidth >= threeColAt) return 3;
    return 2;
  }

  /// الحشوة الأفقية المناسبة حسب العرض المتاح.
  static double horizontalPadding(double availableWidth) {
    if (availableWidth < 600) return 14;
    if (availableWidth < 900) return 18;
    return 24;
  }
}

/// شبكة متجاوبة غير قابلة للتمرير (تُستخدم داخل SingleChildScrollView أو Column):
/// - على الهاتف: تعرض العناصر داخل Column عمودي مطابق تماماً للسابق.
/// - على الشاشات الكبيرة: ترتّبها في صفوف من عمودين أو ثلاثة بلا تمدّد عشوائي وبلا فيض.
class MihrabResponsiveGrid extends StatelessWidget {
  final List<Widget> children;
  final int maxColumns;
  final double twoColAt;
  final double threeColAt;
  final double horizontalGap;
  final double verticalGap;
  final bool equalRowHeight;

  const MihrabResponsiveGrid({
    super.key,
    required this.children,
    this.maxColumns = 2,
    this.twoColAt = 680,
    this.threeColAt = 1040,
    this.horizontalGap = 12,
    this.verticalGap = 11,
    this.equalRowHeight = false,
  });

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = MihrabResponsive.columnsFor(
          constraints.maxWidth,
          twoColAt: twoColAt,
          threeColAt: threeColAt,
          maxColumns: maxColumns,
        );

        if (cols <= 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(height: verticalGap),
                children[i],
              ],
            ],
          );
        }

        final rowCount = (children.length / cols).ceil();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (int r = 0; r < rowCount; r++) ...[
              if (r > 0) SizedBox(height: verticalGap),
              _buildRow(r, cols),
            ],
          ],
        );
      },
    );
  }

  Widget _buildRow(int rowIndex, int cols) {
    final row = Row(
      crossAxisAlignment: equalRowHeight
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.start,
      children: [
        for (int c = 0; c < cols; c++) ...[
          if (c > 0) SizedBox(width: horizontalGap),
          Expanded(
            child: (rowIndex * cols + c) < children.length
                ? children[rowIndex * cols + c]
                : const SizedBox.shrink(),
          ),
        ],
      ],
    );
    return equalRowHeight ? IntrinsicHeight(child: row) : row;
  }
}

/// قائمة كسولة متجاوبة (Lazy ListView.builder):
/// - على الهاتف: تعرض ListView عمودياً مطابقاً تماماً.
/// - على سطح المكتب: تجمع كل عنصرين أو ثلاثة في صف متناسق بارتفاع مرن لا يقصّ النص العربي.
class MihrabResponsiveListView extends StatelessWidget {
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final EdgeInsetsGeometry padding;
  final double maxContentWidth;
  final int maxColumns;
  final double twoColAt;
  final double threeColAt;
  final double horizontalGap;
  final double verticalGap;
  final ScrollController? controller;
  final ScrollPhysics? physics;
  final bool shrinkWrap;
  final Widget? header;
  final Widget? footer;

  const MihrabResponsiveListView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 24),
    this.maxContentWidth = 1160,
    this.maxColumns = 2,
    this.twoColAt = 700,
    this.threeColAt = 1120,
    this.horizontalGap = 12,
    this.verticalGap = 11,
    this.controller,
    this.physics,
    this.shrinkWrap = false,
    this.header,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = MihrabResponsive.columnsFor(
          constraints.maxWidth,
          twoColAt: twoColAt,
          threeColAt: threeColAt,
          maxColumns: maxColumns,
        );

        final rowCount = cols <= 1 ? itemCount : (itemCount / cols).ceil();
        final extraTop = header != null ? 1 : 0;
        final extraBottom = footer != null ? 1 : 0;
        final totalEntries = rowCount + extraTop + extraBottom;

        return ListView.builder(
          controller: controller,
          physics: physics,
          shrinkWrap: shrinkWrap,
          padding: padding,
          itemCount: totalEntries,
          itemBuilder: (context, rawIdx) {
            if (header != null && rawIdx == 0) {
              return _wrapWide(header!, cols > 1);
            }
            if (footer != null && rawIdx == totalEntries - 1) {
              return _wrapWide(footer!, cols > 1);
            }
            final rowIndex = rawIdx - extraTop;
            if (cols <= 1) {
              return Padding(
                padding: EdgeInsets.only(
                  bottom: rowIndex < rowCount - 1 ? verticalGap : 0,
                ),
                child: itemBuilder(context, rowIndex),
              );
            }

            final row = Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int c = 0; c < cols; c++) ...[
                  if (c > 0) SizedBox(width: horizontalGap),
                  Expanded(
                    child: (rowIndex * cols + c) < itemCount
                        ? itemBuilder(context, rowIndex * cols + c)
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            );

            return Padding(
              padding: EdgeInsets.only(
                bottom: rowIndex < rowCount - 1 ? verticalGap : 0,
              ),
              child: _wrapWide(row, true),
            );
          },
        );
      },
    );
  }

  Widget _wrapWide(Widget child, bool constrain) {
    if (!constrain) return child;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxContentWidth),
        child: child,
      ),
    );
  }
}
