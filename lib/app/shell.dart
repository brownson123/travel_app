import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design/icons.dart';
import '../core/design/motion.dart';
import '../core/design/theme.dart';
import '../core/design/tokens.dart';
import '../core/layout/breakpoints.dart';
import '../core/platform/adaptive.dart';
import '../core/widgets/brand.dart';
import '../core/widgets/glass.dart';
import '../data/providers.dart';
import 'router.dart';

typedef _Tab = ({String label, IconData icon, IconData selectedIcon});

const List<_Tab> _tabs = [
  (label: 'Discover', icon: AppIcons.discover, selectedIcon: AppIcons.discoverOn),
  (label: 'Explore', icon: AppIcons.explore, selectedIcon: AppIcons.exploreOn),
  (label: 'Plan', icon: AppIcons.plan, selectedIcon: AppIcons.planOn),
  (label: 'Saved', icon: AppIcons.saved, selectedIcon: AppIcons.savedOn),
  (label: 'Trips', icon: AppIcons.trips, selectedIcon: AppIcons.tripsOn),
];

/// The app frame: a floating tab bar on phones, a navigation rail on
/// tablets and unfolded foldables. The bar slides away on detail pages so
/// photos can run edge to edge.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  GoRouterDelegate? _delegate;
  bool _onTabRoot = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final delegate = GoRouter.of(context).routerDelegate;
    if (delegate != _delegate) {
      _delegate?.removeListener(_syncLocation);
      _delegate = delegate..addListener(_syncLocation);
      _syncLocation();
    }
  }

  @override
  void dispose() {
    _delegate?.removeListener(_syncLocation);
    super.dispose();
  }

  void _syncLocation() {
    final matches = _delegate?.currentConfiguration;
    if (matches == null || matches.isEmpty) return;
    final onRoot = tabRoots.contains(matches.last.matchedLocation);
    if (onRoot != _onTabRoot && mounted) setState(() => _onTabRoot = onRoot);
  }

  void _select(int index) {
    Haptics.selection(context);
    // Tapping the current tab again returns to its first page.
    widget.shell.goBranch(index, initialLocation: index == widget.shell.currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    final wide = context.windowClass.isAtLeastMedium;
    final overlay = context.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        extendBody: true,
        body: wide
            ? Row(
                children: [
                  _Rail(currentIndex: widget.shell.currentIndex, onSelect: _select),
                  Expanded(child: widget.shell),
                ],
              )
            : _NestedInset(onTabRoot: _onTabRoot, bottom: safeBottom, child: widget.shell),
        bottomNavigationBar: wide
            ? null
            : _AutoHide(
                visible: _onTabRoot,
                child: context.isCupertino
                    ? _FloatingTabBar(currentIndex: widget.shell.currentIndex, onSelect: _select)
                    : _MaterialTabBar(currentIndex: widget.shell.currentIndex, onSelect: _select),
              ),
      ),
    );
  }
}

/// With `extendBody`, the Scaffold hands the body the tab bar's height as
/// bottom padding. Detail pages hide the bar, so they get the device's real
/// inset back. The tree shape never changes, so the navigators keep state.
class _NestedInset extends StatelessWidget {
  const _NestedInset({required this.onTabRoot, required this.bottom, required this.child});

  final bool onTabRoot;
  final double bottom;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final data = MediaQuery.of(context);
    return MediaQuery(
      data: onTabRoot ? data : data.copyWith(padding: data.padding.copyWith(bottom: bottom)),
      child: child,
    );
  }
}

/// Slides the tab bar off the bottom edge when [visible] is false.
class _AutoHide extends StatelessWidget {
  const _AutoHide({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(0, 1.3),
        duration: motion(visible ? Dur.slow : Dur.medium),
        curve: visible ? Ease.emphasizedDecelerate : Ease.emphasizedAccelerate,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: motion(Dur.medium),
          child: child,
        ),
      ),
    );
  }
}

/// iOS: a floating Liquid Glass capsule with a highlight that glides
/// between tabs.
class _FloatingTabBar extends ConsumerWidget {
  const _FloatingTabBar({required this.currentIndex, required this.onSelect});

  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    final motion = Motion.of(context);
    final saved = ref.watch(wishlistProvider).value?.length ?? 0;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottom > 0 ? bottom - 6 : 14),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SizedBox(
            height: 64,
            child: Glass(
              padding: const EdgeInsets.all(5),
              // Denser than other glass: the labels must stay readable over
              // bright photos.
              tint: c.bg.withValues(alpha: context.isDark ? 0.66 : 0.74),
              child: LayoutBuilder(builder: (context, constraints) {
                final slot = constraints.maxWidth / _tabs.length;
                return Stack(
                  children: [
                    AnimatedPositioned(
                      duration: motion(Dur.slow),
                      curve: Ease.softBack,
                      left: slot * currentIndex,
                      top: 0,
                      bottom: 0,
                      width: slot,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: c.textHigh.withValues(alpha: context.isDark ? 0.1 : 0.07),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < _tabs.length; i++)
                          Expanded(
                            child: _TabButton(
                              tab: _tabs[i],
                              selected: i == currentIndex,
                              badge: i == 3 && saved > 0 ? '$saved' : null,
                              special: i == 2,
                              onTap: () => onSelect(i),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.tab,
    required this.selected,
    required this.onTap,
    this.badge,
    this.special = false,
  });

  final _Tab tab;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;
  final bool special;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = selected ? c.accent : c.textHigh.withValues(alpha: 0.74);
    Widget icon = Icon(selected ? tab.selectedIcon : tab.icon, size: 24, color: color);
    if (special && !selected) {
      icon = ShaderMask(
        shaderCallback: (rect) => c.sunset.createShader(rect),
        child: Icon(tab.selectedIcon, size: 24, color: Colors.white),
      );
    }
    return Semantics(
      selected: selected,
      button: true,
      label: badge == null ? tab.label : '${tab.label}, $badge',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Badge(
              isLabelVisible: badge != null,
              label: Text(badge ?? ''),
              backgroundColor: c.accent,
              textColor: context.scheme.onPrimary,
              offset: const Offset(8, -6),
              child: AnimatedScale(
                scale: selected ? 1.08 : 1,
                duration: const Duration(milliseconds: 300),
                curve: Ease.softBack,
                child: icon,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              tab.label,
              maxLines: 1,
              style: context.text.labelMedium!.copyWith(
                fontSize: 10.5,
                color: color,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Android: an edge-to-edge Material 3 bar over a frosted backdrop, with the
/// pill indicator and ripples Android users expect.
class _MaterialTabBar extends ConsumerWidget {
  const _MaterialTabBar({required this.currentIndex, required this.onSelect});

  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final saved = ref.watch(wishlistProvider).value?.length ?? 0;
    return Glass(
      borderRadius: BorderRadius.zero,
      tint: c.surface1.withValues(alpha: context.isDark ? 0.78 : 0.86),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          indicatorColor: c.accent.withValues(alpha: 0.2),
          height: 72,
          labelTextStyle: WidgetStateProperty.resolveWith(
            (s) => context.text.labelMedium!.copyWith(
              color: s.contains(WidgetState.selected) ? c.textHigh : c.textMid,
              fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (s) => IconThemeData(
              color: s.contains(WidgetState.selected) ? c.accent : c.textMid,
              size: 24,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: currentIndex,
          onDestinationSelected: onSelect,
          elevation: 0,
          destinations: [
            for (var i = 0; i < _tabs.length; i++)
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: i == 3 && saved > 0,
                  label: Text('$saved'),
                  backgroundColor: c.accent,
                  textColor: context.scheme.onPrimary,
                  child: Icon(_tabs[i].icon),
                ),
                selectedIcon: Icon(_tabs[i].selectedIcon),
                label: _tabs[i].label,
              ),
          ],
        ),
      ),
    );
  }
}

/// Tablets and unfolded foldables: a slim glass rail with the logo on top
/// and the profile at the bottom.
class _Rail extends ConsumerWidget {
  const _Rail({required this.currentIndex, required this.onSelect});

  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final user = ref.watch(currentUserProvider);
    final padding = MediaQuery.paddingOf(context);
    return Container(
      width: 96 + padding.left,
      padding: EdgeInsets.only(left: padding.left, top: padding.top + 20, bottom: padding.bottom + 20),
      decoration: BoxDecoration(
        color: c.surface1.withValues(alpha: 0.6),
        border: Border(right: BorderSide(color: context.scheme.outlineVariant)),
      ),
      child: Column(
        children: [
          const BrandMark(size: 40),
          const SizedBox(height: 36),
          for (var i = 0; i < _tabs.length; i++) ...[
            _RailItem(
              tab: _tabs[i],
              selected: i == currentIndex,
              onTap: () => onSelect(i),
            ),
            const SizedBox(height: 10),
          ],
          const Spacer(),
          Tooltip(
            message: 'Profile and settings',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => context.push('/profile'),
              child: Avatar(initials: user?.initials ?? '?', size: 44),
            ),
          ),
        ],
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({required this.tab, required this.selected, required this.onTap});

  final _Tab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      selected: selected,
      button: true,
      label: tab.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.md),
        child: SizedBox(
          width: 76,
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Ease.emphasized,
                width: 60,
                height: 34,
                decoration: BoxDecoration(
                  color: selected ? c.accent.withValues(alpha: 0.2) : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Icon(
                  selected ? tab.selectedIcon : tab.icon,
                  color: selected ? c.accent : c.textMid,
                  size: 24,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                tab.label,
                style: context.text.labelMedium!.copyWith(
                  color: selected ? c.textHigh : c.textMid,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Switches tabs with a quick fade-through, keeping every tab's state.
class FadeThroughBranches extends StatefulWidget {
  const FadeThroughBranches({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<FadeThroughBranches> createState() => _FadeThroughBranchesState();
}

class _FadeThroughBranchesState extends State<FadeThroughBranches> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    value: 1,
  )..addStatusListener((_) => setState(() {}));
  int? _previous;

  late final Animation<double> _fadeIn = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.25, 1, curve: Curves.easeOut),
  );
  late final Animation<double> _fadeOut = ReverseAnimation(
    CurvedAnimation(parent: _controller, curve: const Interval(0, 0.3, curve: Curves.easeIn)),
  );
  late final Animation<double> _scaleIn = Tween<double>(begin: 0.985, end: 1).animate(
    CurvedAnimation(parent: _controller, curve: Ease.emphasizedDecelerate),
  );

  @override
  void didUpdateWidget(FadeThroughBranches oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      _previous = oldWidget.index;
      if (Motion.of(context).reduced) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animating = _controller.isAnimating;
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          _branch(i, current: i == widget.index, leaving: animating && i == _previous),
      ],
    );
  }

  // Every branch keeps the same widget structure whatever its state, so its
  // navigator (and back stack) is never rebuilt from scratch.
  Widget _branch(int i, {required bool current, required bool leaving}) {
    const still = AlwaysStoppedAnimation<double>(1);
    return Offstage(
      offstage: !current && !leaving,
      child: TickerMode(
        enabled: current,
        child: IgnorePointer(
          ignoring: !current,
          child: FadeTransition(
            opacity: current ? _fadeIn : (leaving ? _fadeOut : still),
            child: ScaleTransition(
              scale: current ? _scaleIn : still,
              child: RepaintBoundary(child: widget.children[i]),
            ),
          ),
        ),
      ),
    );
  }
}
