import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/icons.dart';
import '../../../core/design/motion.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/platform/adaptive.dart';
import '../../../core/widgets/glass.dart';
import '../../../data/providers.dart';

/// Heart toggle for a trip. The heart pops and fills when you save, and a
/// short message confirms it with a shortcut to the Saved tab.
class SaveButton extends ConsumerStatefulWidget {
  const SaveButton({super.key, required this.tripId, this.compact = false, this.onPhoto = true});

  final String tripId;
  final bool compact;
  final bool onPhoto;

  @override
  ConsumerState<SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends ConsumerState<SaveButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final saved = await ref.read(userActionsProvider).toggleSaved(widget.tripId);
    if (!mounted) return;
    Haptics.toggle(context, on: saved);
    if (saved && !Motion.of(context).reduced) _pop.forward(from: 0);
    final trip = ref.read(catalogProvider).trip(widget.tripId);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(saved ? 'Saved ${trip?.title ?? 'trip'}' : 'Removed from Saved'),
          duration: const Duration(seconds: 2),
          action: saved
              ? null
              : SnackBarAction(
                  label: 'Undo',
                  onPressed: () => ref.read(userActionsProvider).toggleSaved(widget.tripId),
                ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(isSavedProvider(widget.tripId));
    final c = context.colors;
    final size = widget.compact ? 36.0 : 42.0;
    final scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1, end: 1.35).chain(CurveTween(curve: Curves.easeOut)),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.35, end: 1).chain(CurveTween(curve: Ease.softBack)),
        weight: 70,
      ),
    ]).animate(_pop);

    return Semantics(
      button: true,
      toggled: saved,
      label: saved ? 'Saved. Remove from Saved' : 'Save trip',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Glass(
          onPhoto: widget.onPhoto,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _toggle,
              child: Center(
                child: ScaleTransition(
                  scale: scale,
                  child: AnimatedSwitcher(
                    duration: Dur.quick,
                    transitionBuilder: (child, a) => FadeTransition(opacity: a, child: child),
                    child: Icon(
                      saved ? AppIcons.savedOn : AppIcons.saved,
                      key: ValueKey(saved),
                      size: size * 0.48,
                      color: saved ? c.accentAlt : (widget.onPhoto ? Colors.white : c.textHigh),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
