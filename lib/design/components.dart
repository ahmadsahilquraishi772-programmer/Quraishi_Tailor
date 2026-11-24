import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'strings.dart';

/// Shared building blocks so every screen looks and behaves the same.

const brandLogoAsset = 'assets/brand/logo.png';

BrandColors brandOf(BuildContext context) =>
    Theme.of(context).extension<BrandColors>() ??
    BrandColors(
      gradient: Palette.royal.gradient,
      accent: Palette.royal.accent,
      glow: Palette.royal.gradient.first.withValues(alpha: 0.4),
      tag: Palette.royal.tagColors!,
      frame: Palette.royal.frameColors!,
      onFrame: Colors.white,
      nav: Palette.royal.frameColors!.first,
      onNav: Colors.white70,
    );

/// Shows a short floating confirmation, replacing any visible one.
void showNotice(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Centers content and caps its width on large screens.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: Design.maxContent),
      child: child,
    ),
  );
}

/// Soft brand-colored glows behind the app. Plain gradients, no blur
/// filters, so it costs almost nothing to paint.
class AuroraBackground extends StatelessWidget {
  const AuroraBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final brand = brandOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: brand.frame,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -180,
            right: -140,
            child: _Glow(color: brand.gradient.first, size: 460),
          ),
          Positioned(
            bottom: -220,
            left: -160,
            child: _Glow(color: brand.accent, size: 500),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color.withValues(alpha: 0.2), color.withValues(alpha: 0)],
          ),
        ),
      ),
    ),
  );
}

/// The Quraishi Tailor logo with an optional brand glow.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 40, this.glow = true});
  final double size;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.22);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: glow
            ? [
                BoxShadow(
                  color: brandOf(context).glow,
                  blurRadius: size * 0.4,
                  spreadRadius: -size * 0.06,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          brandLogoAsset,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
          semanticLabel: 'Quraishi Tailor',
          errorBuilder: (_, _, _) => SizedBox.square(dimension: size),
        ),
      ),
    );
  }
}

/// Rounded square with the brand gradient and a white icon.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.size = 40});
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: brandOf(context).linear,
      borderRadius: BorderRadius.circular(size * 0.32),
    ),
    child: SizedBox.square(
      dimension: size,
      child: Icon(icon, color: Colors.white, size: size * 0.5),
    ),
  );
}

/// Gradient circle with up to two initials.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(this.name, {super.key, this.size = 48});
  final String name;
  final double size;

  String get initials => name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2)
      .map((part) => String.fromCharCode(part.runes.first).toUpperCase())
      .join();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: brandOf(context).linear,
      ),
      child: initials.isEmpty
          ? Icon(Icons.person_rounded, color: Colors.white, size: size * 0.55)
          : Text(
              initials,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: size * 0.36,
              ),
            ),
    ),
  );
}

/// A customer's photo in a ringed circle, or their initials when no photo.
class CustomerAvatar extends StatelessWidget {
  const CustomerAvatar({
    super.key,
    required this.name,
    this.photo,
    this.size = 48,
  });
  final String name;
  final Uint8List? photo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bytes = photo;
    if (bytes == null) return InitialsAvatar(name, size: size);
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: brandOf(context).linear,
      ),
      child: ClipOval(
        child: Image(
          image: ResizeImage(
            MemoryImage(bytes),
            width: (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
          ),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          semanticLabel: name,
          errorBuilder: (_, _, _) => InitialsAvatar(name, size: size),
        ),
      ),
    );
  }
}

/// Large page title with a supporting line.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
  });
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                title,
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: brandOf(context).onFrame,
                ),
              ),
              Text(
                subtitle,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: brandOf(context).onFrame.withValues(alpha: 0.75),
                ),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Icon + title row used at the top of panels.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.icon, this.trailing});
  final String title;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      if (icon case final icon?) IconBadge(icon, size: 36),
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      ?trailing,
    ],
  );
}

/// Card surface for a group of related content.
class SectionPanel extends StatelessWidget {
  const SectionPanel({
    super.key,
    required this.child,
    this.title,
    this.icon,
    this.trailing,
  });
  final Widget child;
  final String? title;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(Design.inset),
      child: title == null
          ? child
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                SectionTitle(title!, icon: icon, trailing: trailing),
                child,
              ],
            ),
    ),
  );
}

/// Inline message announced to screen readers.
class StatusMessage extends StatelessWidget {
  const StatusMessage(this.message, {super.key, this.error = true});
  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = error ? scheme.error : scheme.primary;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          // Opaque, so it stays readable on the coloured page frame too.
          color: Color.alphaBlend(
            color.withValues(alpha: 0.12),
            scheme.surfaceContainerLowest,
          ),
          borderRadius: Design.radius,
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          spacing: 10,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              error ? Icons.error_outline : Icons.check_circle_outline,
              color: color,
              size: 20,
            ),
            Expanded(
              child: Text(message, style: TextStyle(color: scheme.onSurface)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Friendly placeholder for empty lists.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onFrame = brandOf(context).onFrame;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(
        spacing: 12,
        children: [
          IconBadge(icon, size: 72),
          const SizedBox(height: 4),
          Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(color: onFrame),
            textAlign: TextAlign.center,
          ),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: onFrame.withValues(alpha: 0.75),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// Previous / next controls for offset-based pages.
class Pager extends StatelessWidget {
  const Pager({
    super.key,
    required this.offset,
    required this.pageSize,
    required this.rowCount,
    required this.onChanged,
    this.previousLabel,
    this.nextLabel,
  });
  final int offset;
  final int pageSize;
  final int rowCount;
  final ValueChanged<int> onChanged;
  final String? previousLabel;
  final String? nextLabel;

  @override
  Widget build(BuildContext context) {
    final hasPrevious = offset > 0;
    final hasNext = rowCount == pageSize;
    if (!hasPrevious && !hasNext) return const SizedBox.shrink();
    final tr = Tr.of(context);
    return Row(
      spacing: 12,
      children: [
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: hasPrevious ? () => onChanged(offset - pageSize) : null,
            icon: const Icon(Icons.chevron_left_rounded),
            label: Text(previousLabel ?? tr.previous),
          ),
        ),
        Text(
          tr.n(offset ~/ pageSize + 1),
          style: TextStyle(color: brandOf(context).onFrame),
        ),
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: hasNext ? () => onChanged(offset + pageSize) : null,
            icon: const Icon(Icons.chevron_right_rounded),
            label: Text(nextLabel ?? tr.next),
          ),
        ),
      ],
    );
  }
}

/// Cancel + primary save buttons at the bottom of a form.
class FormActions extends StatelessWidget {
  const FormActions({
    super.key,
    required this.saveLabel,
    required this.onSave,
    required this.onCancel,
  });
  final String saveLabel;
  final VoidCallback? onSave;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      Expanded(
        child: FilledButton.tonal(
          onPressed: onCancel,
          style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
          child: Text(Tr.of(context).cancel),
        ),
      ),
      Expanded(
        flex: 2,
        child: GradientButton(
          label: saveLabel,
          icon: Icons.save_outlined,
          onPressed: onSave,
        ),
      ),
    ],
  );
}

/// Screen header as in the app design: an optional action on the start
/// side (right in Persian), a centred title, and a ← back arrow at the end.
class BackHeader extends StatelessWidget {
  const BackHeader({
    super.key,
    required this.title,
    required this.onBack,
    this.subtitle,
    this.action,
  });
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onFrame = brandOf(context).onFrame;
    const side = 48.0;
    return Row(
      children: [
        SizedBox(width: side, child: action),
        Expanded(
          child: Column(
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: onFrame,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (subtitle case final subtitle?)
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: onFrame.withValues(alpha: 0.75),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          width: side,
          child: onBack == null
              ? null
              : IconButton(
                  tooltip: Tr.of(context).back,
                  onPressed: onBack,
                  color: onFrame,
                  // The design uses a left-pointing arrow in both languages.
                  icon: const Directionality(
                    textDirection: TextDirection.ltr,
                    child: Icon(Icons.arrow_back_rounded),
                  ),
                ),
        ),
      ],
    );
  }
}

/// Round orange "+" action used in headers.
class CircleAction extends StatelessWidget {
  const CircleAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        width: 42,
        height: 42,
        decoration: BoxDecoration(gradient: brandOf(context).linear),
        child: InkWell(
          onTap: onPressed,
          child: Icon(icon, color: Colors.white),
        ),
      ),
    ),
  );
}

/// Full-width pink-to-orange action button.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        borderRadius: Design.radius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          height: 54,
          decoration: BoxDecoration(gradient: brandOf(context).linear),
          child: InkWell(
            onTap: onPressed,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                if (icon case final icon?) Icon(icon, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A gradient "raised tile" bottom bar, like premium mobile apps.
class GradientNavBar extends StatelessWidget {
  const GradientNavBar({
    super.key,
    required this.selected,
    required this.items,
    required this.onSelect,
  });
  final int selected;
  final List<({IconData icon, IconData activeIcon, String label})> items;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brand = brandOf(context);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Container(
        height: 74,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
          color: brand.nav,
          borderRadius: const BorderRadius.all(Radius.circular(28)),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.35),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.28),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            for (final (index, item) in items.indexed)
              Expanded(
                child: _NavItem(
                  icon: index == selected ? item.activeIcon : item.icon,
                  label: item.label,
                  active: index == selected,
                  gradient: brand.linear,
                  inactive: brand.onNav,
                  onTap: () => onSelect(index),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.gradient,
    required this.inactive,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool active;
  final Gradient gradient;
  final Color inactive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? Colors.white : inactive;
    return Semantics(
      selected: active,
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        child: AnimatedContainer(
          duration: Design.transition,
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            gradient: active ? gradient : null,
            borderRadius: const BorderRadius.all(Radius.circular(20)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 3,
            children: [
              Icon(icon, color: color, size: 22),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      color: color,
                      fontSize: 11.5,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
