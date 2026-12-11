import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Platform helpers. They read the platform from the theme rather than from
/// `dart:io`, so iOS and Android behaviour can be previewed anywhere
/// (tests, web builds) by overriding `ThemeData.platform`.
extension PlatformContextX on BuildContext {
  TargetPlatform get platform => Theme.of(this).platform;

  bool get isCupertino =>
      platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
}

/// Haptics tuned per platform. iOS users expect a tick on most selection
/// changes; on Android, haptics are reserved for bigger moments.
abstract final class Haptics {
  static void selection(BuildContext context) {
    if (context.isCupertino) HapticFeedback.selectionClick();
  }

  static void tap(BuildContext context) {
    if (context.isCupertino) {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  static void toggle(BuildContext context, {required bool on}) {
    if (context.isCupertino) {
      on ? HapticFeedback.mediumImpact() : HapticFeedback.lightImpact();
    } else if (on) {
      HapticFeedback.lightImpact();
    }
  }

  static void success() => HapticFeedback.successNotification();
  static void warning() => HapticFeedback.warningNotification();
  static void heavy() => HapticFeedback.heavyImpact();
}

/// Scroll physics: iOS bounces, Android stretches (Material's default glow
/// replacement). Both come from [ScrollConfiguration]; this exists for the
/// few places that need explicit physics, like page views.
ScrollPhysics adaptivePhysics(BuildContext context) => context.isCupertino
    ? const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics())
    : const ClampingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

/// Opens a sheet the platform's way: an iOS page sheet (with the presenting
/// screen scaling back) for tall content on iOS, a Material bottom sheet
/// with a drag handle everywhere else.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required Widget Function(BuildContext context, ScrollController? controller) builder,
  bool tall = false,
}) {
  if (tall && context.isCupertino) {
    return showCupertinoSheet<T>(
      context: context,
      showDragHandle: true,
      scrollableBuilder: (context, controller) => Material(
        color: Theme.of(context).bottomSheetTheme.backgroundColor,
        child: builder(context, controller),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) {
      if (!tall) return builder(context, null);
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.86,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        builder: (context, controller) => builder(context, controller),
      );
    },
  );
}

/// A confirm dialog that looks native on both platforms.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Keep it',
  bool destructive = false,
}) async {
  final result = await showAdaptiveDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (context) => AlertDialog.adaptive(
      title: Text(title),
      content: Text(message),
      actions: [
        _action(context, cancelLabel, () => Navigator.pop(context, false)),
        _action(
          context,
          confirmLabel,
          () => Navigator.pop(context, true),
          destructive: destructive,
          isDefault: !destructive,
        ),
      ],
    ),
  );
  return result ?? false;
}

Widget _action(
  BuildContext context,
  String label,
  VoidCallback onPressed, {
  bool destructive = false,
  bool isDefault = false,
}) {
  if (context.isCupertino) {
    return CupertinoDialogAction(
      onPressed: onPressed,
      isDestructiveAction: destructive,
      isDefaultAction: isDefault,
      child: Text(label),
    );
  }
  return TextButton(
    onPressed: onPressed,
    style: destructive
        ? TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error)
        : null,
    child: Text(label),
  );
}
