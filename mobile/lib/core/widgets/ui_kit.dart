import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'shimmer_skeleton.dart';

/// Flagship zero-elevation Bento Surface Card (`16px` radius, `1px` crisp hairline border).
/// Supports optional RTL-aware start-edge color accent bar and smooth InkWell tap response.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.borderColor,
    this.backgroundColor,
    this.borderRadius = 16,
    this.startAccentColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Color? backgroundColor;
  final double borderRadius;
  final Color? startAccentColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = backgroundColor ?? AppColors.surface(isDark);
    final border = borderColor ?? AppColors.border(isDark);

    Widget content = Padding(padding: padding, child: child);

    if (startAccentColor != null) {
      content = Stack(
        children: [
          PositionedDirectional(
            start: 0,
            top: 0,
            bottom: 0,
            width: 4,
            child: ColoredBox(color: startAccentColor!),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4),
            child: content,
          ),
        ],
      );
    }

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius),
        side: BorderSide(color: border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              splashColor: AppColors.primaryBlue.withValues(alpha: 0.06),
              highlightColor: AppColors.primaryBlue.withValues(alpha: 0.03),
              child: content,
            )
          : content,
    );
  }
}

/// Executive 2x2 Bento KPI Card with tinted icon squircle, bold tabular number,
/// RTL-aware directional arrow, highlight ring, and optional live mini progress bar.
class KpiBentoCard extends StatelessWidget {
  const KpiBentoCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.subtitle,
    this.highlightBorder = false,
    this.progress,
    this.ltrValue = false,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
  final String? subtitle;
  final bool highlightBorder;
  final double? progress;
  final bool ltrValue;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final palette = AppColors.pillPalette(accent, isDark: isDark);
    final muted = AppColors.textSecondary(isDark);

    final valueWidget = Text(
      value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        height: 1.1,
        letterSpacing: -0.5,
        color: highlightBorder ? palette.text : AppColors.textPrimary(isDark),
        fontFeatures: AppTheme.tabularNums,
      ),
    );

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      borderColor: highlightBorder
          ? accent.withValues(alpha: isDark ? 0.5 : 0.45)
          : AppColors.border(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: palette.bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: palette.dot.withValues(alpha: 0.16),
                  ),
                ),
                child: Icon(icon, size: 18, color: palette.text),
              ),
              const Spacer(),
              Transform.flip(
                flipX: isRtl,
                child: Icon(
                  Icons.arrow_outward_rounded,
                  size: 16,
                  color: muted.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (ltrValue)
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: valueWidget,
                )
              else
                valueWidget,
              const SizedBox(height: 4),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: muted,
                ),
              ),
              if (progress != null) ...[
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: progress!.clamp(0.0, 1.0),
                    minHeight: 4,
                    backgroundColor:
                        isDark ? AppColors.darkBorder : AppColors.lightSubtle,
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),
                ),
              ] else if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: muted),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Full-width centered Empty State card with tinted icon squircle, title, subtitle & optional CTA.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.accent = AppColors.primaryBlue,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppColors.pillPalette(accent, isDark: isDark);
    final muted = AppColors.textSecondary(isDark);

    return SizedBox(
      width: double.infinity,
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: palette.bg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: palette.dot.withValues(alpha: 0.16)),
              ),
              child: Icon(icon, size: 25, color: palette.text),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: muted, height: 1.4),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Clean modern segmented control replacing Material 3's bulky lavender SegmentedButton.
class AppSegmentedControl<T> extends StatelessWidget {
  const AppSegmentedControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<({T value, String label})> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.subtle(isDark),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border(isDark)),
      ),
      child: Row(
        children: options.map((opt) {
          final isSelected = opt.value == selected;
          return Expanded(
            child: Material(
              color: isSelected ? AppColors.primaryBlue : Colors.transparent,
              borderRadius: BorderRadius.circular(9.5),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onChanged(opt.value),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  child: Text(
                    opt.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? Colors.white
                          : AppColors.textSecondary(isDark),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Clean external field label wrapper (prevents floating Material label clipping on Arabic text).
class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.child,
  });

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary(isDark),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Crisp initials avatar with tinted or solid royal-blue surface.
class AvatarCircle extends StatelessWidget {
  const AvatarCircle({
    super.key,
    required this.name,
    this.size = 36,
    this.accent = AppColors.primaryBlue,
    this.solid = false,
  });

  final String name;
  final double size;
  final Color accent;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppColors.pillPalette(accent, isDark: isDark);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: solid ? accent : palette.bg,
        shape: BoxShape.circle,
        border: Border.all(
          color: solid
              ? Colors.white.withValues(alpha: 0.2)
              : palette.dot.withValues(alpha: 0.2),
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        userInitials(name),
        style: TextStyle(
          color: solid ? Colors.white : palette.text,
          fontSize: size * 0.34,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Custom slim rounded progress bar with tabular percentage label.
class SlimProgressBar extends StatelessWidget {
  const SlimProgressBar({
    super.key,
    required this.percent,
    this.color = AppColors.primaryBlue,
    this.height = 6.5,
    this.showLabel = true,
  });

  final int percent;
  final Color color;
  final double height;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final clamped = percent.clamp(0, 100);

    return Row(
      children: [
        Expanded(
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkBorder : AppColors.lightSubtle,
              borderRadius: BorderRadius.circular(999),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    width: constraints.maxWidth * (clamped / 100.0),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        if (showLabel) ...[
          const SizedBox(width: 10),
          Text(
            '$clamped%',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(isDark),
              fontFeatures: AppTheme.tabularNums,
            ),
          ),
        ],
      ],
    );
  }
}

/// Consistent section header row with optional count badge and trailing action.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.count,
    this.trailing,
  });

  final String title;
  final int? count;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
            color: AppColors.textPrimary(isDark),
          ),
        ),
        if (count != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkBorder : AppColors.lightSubtle,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary(isDark),
                fontFeatures: AppTheme.tabularNums,
              ),
            ),
          ),
        ],
        const Spacer(),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Apple-style rounded drag handle for ModalBottomSheets.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.muted.withValues(alpha: 0.32),
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}
