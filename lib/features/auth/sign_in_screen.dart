import 'package:animations/animations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/design/icons.dart';
import '../../core/design/motion.dart';
import '../../core/design/theme.dart';
import '../../core/design/tokens.dart';
import '../../core/design/typography.dart';
import '../../core/layout/breakpoints.dart';
import '../../core/platform/adaptive.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/photo.dart';
import '../../data/providers.dart';
import '../../data/repositories/auth_repository.dart';

/// Sign in with Apple needs the App ID and a Services ID set up in an Apple
/// developer account, so with Firebase it stays off until
/// `--dart-define=APPLE_SIGN_IN=true`. Demo mode always shows it on iOS.
const _appleSignIn = bool.fromEnvironment('APPLE_SIGN_IN');

enum _Busy { apple, google, email, guest, reset }

/// Apple (on iOS), Google, email or a guest look around. Opened from Profile
/// with [upgrade], it turns a guest into an account and keeps their trips.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key, this.upgrade = false});

  final bool upgrade;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _emailForm = false;
  late bool _creating = widget.upgrade;
  bool _showPassword = false;
  _Busy? _busy;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  AuthRepository get _auth => ref.read(authRepositoryProvider);

  Future<void> _run(_Busy what, Future<void> Function() action) async {
    if (_busy != null) return;
    setState(() {
      _busy = what;
      _error = null;
    });
    try {
      await action();
      if (mounted && what != _Busy.reset) Haptics.success();
      // On success the router notices the new user and moves on.
    } on AuthFailure catch (e) {
      if (!mounted) return;
      Haptics.warning();
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      Haptics.warning();
      setState(() => _error = 'Something went wrong. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _submitEmail() {
    TextInput.finishAutofillContext();
    _run(_Busy.email, () async {
      if (_creating) {
        await _auth.createAccount(name: _name.text, email: _email.text, password: _password.text);
      } else {
        await _auth.signInWithEmail(email: _email.text, password: _password.text);
      }
    });
  }

  void _resetPassword() {
    if (_email.text.trim().isEmpty) {
      setState(() => _error = 'Type your email above, then tap “Forgot password?” again.');
      return;
    }
    _run(_Busy.reset, () async {
      await _auth.sendPasswordReset(_email.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('If ${_email.text.trim()} has an account, a reset link is on its way.')),
      );
    });
  }

  void _showEmail(bool show) {
    Haptics.selection(context);
    setState(() {
      _emailForm = show;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final photo = catalog.scenes['auth'] ?? catalog.trips.first.hero;
    final size = MediaQuery.sizeOf(context);
    final split = context.windowClass.isAtLeastExpanded && size.width > size.height;
    final floating = !split && context.windowClass.isAtLeastMedium;

    final card = _Card(
      style: split ? _CardStyle.plain : (floating ? _CardStyle.floating : _CardStyle.docked),
      child: _content(context),
    );

    final Widget body;
    if (split) {
      body = Row(
        children: [
          Expanded(
            flex: 11,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Photo(photo),
                const _Shade(),
                Positioned(
                  left: context.gutter,
                  top: MediaQuery.paddingOf(context).top + Space.xl,
                  child: const Wordmark(size: 28, color: Colors.white),
                ),
                Positioned(
                  left: context.gutter,
                  right: context.gutter,
                  bottom: context.gutter + MediaQuery.paddingOf(context).bottom,
                  child: Text(
                    'Go\nelsewhere.',
                    style: context.text.displayLarge!.copyWith(
                      color: Colors.white,
                      fontSize: 96,
                      height: 0.95,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 9,
            child: _Scroll(
              child: Center(
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: card),
              ),
            ),
          ),
        ],
      );
    } else {
      body = Stack(
        fit: StackFit.expand,
        children: [
          Photo(photo),
          const _Shade(),
          _Scroll(
            child: Column(
              children: [
                const _Logo(),
                const Spacer(),
                if (floating)
                  Padding(
                    padding: EdgeInsets.only(bottom: Space.xxl + MediaQuery.paddingOf(context).bottom),
                    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: card),
                  )
                else
                  card,
              ],
            ),
          ),
        ],
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: split && !context.isDark ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: context.colors.bg,
        body: Stack(
          children: [
            body,
            if (widget.upgrade)
              Positioned(
                top: MediaQuery.paddingOf(context).top + Space.xs,
                left: context.gutter - Space.xs,
                child: GlassIconButton(
                  icon: AppIcons.close,
                  tooltip: 'Not now',
                  onPressed: () => goBack(context, fallback: '/profile'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final motion = Motion.of(context);
    return AnimatedSize(
      duration: motion.medium,
      curve: Ease.emphasized,
      alignment: Alignment.bottomCenter,
      child: PageTransitionSwitcher(
        duration: motion.slow,
        reverse: !_emailForm,
        transitionBuilder: (child, animation, secondary) => SharedAxisTransition(
          animation: animation,
          secondaryAnimation: secondary,
          transitionType: SharedAxisTransitionType.horizontal,
          fillColor: Colors.transparent,
          child: child,
        ),
        layoutBuilder: (entries) => Stack(alignment: Alignment.topCenter, children: entries),
        child: _emailForm
            ? KeyedSubtree(key: const ValueKey('email'), child: _emailFields(context))
            : KeyedSubtree(key: const ValueKey('choices'), child: _choices(context)),
      ),
    );
  }

  Widget _choices(BuildContext context) {
    final demo = ref.watch(backendModeProvider) == BackendMode.demo;
    final showApple = context.isCupertino && (demo || _appleSignIn);
    final c = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.upgrade ? 'Keep your trips.' : 'Pack your bags.', style: context.text.displaySmall),
        const SizedBox(height: Space.xs),
        Text(
          widget.upgrade
              ? 'Make an account and everything you saved or booked as a guest comes with you.'
              : 'Sign in to keep your saved trips and bookings with you.',
          style: context.text.bodyMedium!.copyWith(color: c.textMid),
        ),
        const SizedBox(height: Space.xl),
        if (showApple) ...[
          _AuthButton(
            icon: AppIcons.apple,
            label: 'Continue with Apple',
            // Apple's own style: white on dark, black on light.
            background: context.isDark ? Colors.white : Colors.black,
            foreground: context.isDark ? Colors.black : Colors.white,
            busy: _busy == _Busy.apple,
            onPressed: _busy == null ? () => _run(_Busy.apple, _auth.signInWithApple) : null,
          ),
          const SizedBox(height: Space.sm),
        ],
        _AuthButton(
          icon: AppIcons.google,
          label: 'Continue with Google',
          busy: _busy == _Busy.google,
          onPressed: _busy == null ? () => _run(_Busy.google, _auth.signInWithGoogle) : null,
        ),
        const SizedBox(height: Space.sm),
        _AuthButton(
          icon: AppIcons.envelope,
          label: 'Continue with email',
          onPressed: _busy == null ? () => _showEmail(true) : null,
        ),
        _ErrorLine(_error),
        if (!widget.upgrade) ...[
          const SizedBox(height: Space.sm),
          Center(
            child: TextButton(
              onPressed: _busy == null ? () => _run(_Busy.guest, _auth.continueAsGuest) : null,
              style: TextButton.styleFrom(foregroundColor: c.textHigh),
              child: _busy == _Busy.guest
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                    )
                  : const Text('Look around first'),
            ),
          ),
        ],
        if (demo) ...[const SizedBox(height: Space.xs), const _DemoNote()],
      ],
    );
  }

  Widget _emailFields(BuildContext context) {
    final c = context.colors;
    final busy = _busy != null;
    return AutofillGroup(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: busy ? null : () => _showEmail(false),
                tooltip: 'All sign-in options',
                icon: Icon(context.isCupertino ? AppIcons.back : AppIcons.backAndroid),
                style: IconButton.styleFrom(backgroundColor: c.surface2, fixedSize: const Size(44, 44)),
              ),
              const Spacer(),
              _ModeSwitch(
                creating: _creating,
                onChanged: busy
                    ? null
                    : (creating) {
                        Haptics.selection(context);
                        setState(() {
                          _creating = creating;
                          _error = null;
                        });
                      },
              ),
            ],
          ),
          const SizedBox(height: Space.lg),
          Text(_creating ? 'Make an account' : 'Welcome back', style: context.text.displaySmall),
          const SizedBox(height: Space.lg),
          AnimatedSize(
            duration: Motion.of(context).medium,
            curve: Ease.emphasized,
            child: _creating
                ? Padding(
                    padding: const EdgeInsets.only(bottom: Space.sm),
                    child: TextField(
                      controller: _name,
                      enabled: !busy,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.name],
                      decoration: InputDecoration(
                        labelText: 'Your name',
                        prefixIcon: Icon(AppIcons.user, size: 20),
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          TextField(
            controller: _email,
            enabled: !busy,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(labelText: 'Email', prefixIcon: Icon(AppIcons.envelope, size: 20)),
          ),
          const SizedBox(height: Space.sm),
          TextField(
            controller: _password,
            enabled: !busy,
            obscureText: !_showPassword,
            textInputAction: TextInputAction.done,
            autofillHints: [_creating ? AutofillHints.newPassword : AutofillHints.password],
            onSubmitted: (_) => _submitEmail(),
            decoration: InputDecoration(
              labelText: 'Password',
              helperText: _creating ? 'At least 6 characters.' : null,
              prefixIcon: Icon(AppIcons.lock, size: 20),
              suffixIcon: IconButton(
                tooltip: _showPassword ? 'Hide password' : 'Show password',
                onPressed: () => setState(() => _showPassword = !_showPassword),
                icon: Icon(_showPassword ? AppIcons.eyeOff : AppIcons.eye, size: 20),
              ),
            ),
          ),
          if (!_creating)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: busy ? null : _resetPassword,
                child: _busy == _Busy.reset
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                      )
                    : const Text('Forgot password?'),
              ),
            )
          else
            const SizedBox(height: Space.md),
          _ErrorLine(_error),
          const SizedBox(height: Space.sm),
          SunsetButton(
            label: _creating ? 'Create account' : 'Sign in',
            loading: _busy == _Busy.email,
            onPressed: busy ? null : _submitEmail,
          ),
        ],
      ),
    );
  }
}

enum _CardStyle { docked, floating, plain }

/// What holds the sign-in options: a sheet docked to the bottom on phones,
/// a floating card on portrait tablets, and plain beside the photo on wide
/// screens.
class _Card extends StatelessWidget {
  const _Card({required this.child, required this.style});

  final Widget child;
  final _CardStyle style;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final docked = style == _CardStyle.docked;
    final side = docked ? context.gutter : Space.xxl;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        side,
        Space.xxl,
        side,
        Space.xl + (docked ? MediaQuery.paddingOf(context).bottom : 0),
      ),
      decoration: style == _CardStyle.plain
          ? null
          : BoxDecoration(
              color: c.bg,
              borderRadius: docked ? Radii.sheetRadius : BorderRadius.circular(Radii.xl),
              border: Border.all(color: context.scheme.outlineVariant.withValues(alpha: 0.6), width: 0.8),
              boxShadow: docked
                  ? null
                  : const [BoxShadow(color: Color(0x66000000), blurRadius: 48, offset: Offset(0, 24))],
            ),
      child: child,
    ).entrance(context, delay: const Duration(milliseconds: 120), dy: 0.08);
  }
}

/// Lets the content scroll when the keyboard leaves too little room, and
/// otherwise fills the screen.
class _Scroll extends StatelessWidget {
  const _Scroll({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: adaptivePhysics(context),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: IntrinsicHeight(child: child),
        ),
      ),
    );
  }
}

/// The mark rises over the wordmark as the screen opens.
class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + Space.huge),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: Motion.of(context).reduced ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 1400),
        curve: Ease.emphasizedDecelerate,
        builder: (context, t, _) => Column(
          children: [
            BrandMark(size: 72, sunrise: t),
            const SizedBox(height: Space.md),
            Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Text(
                'Elsewhere',
                style: context.text.displayMedium!.copyWith(color: Colors.white, height: 1),
              ),
            ),
            const SizedBox(height: Space.xxs),
            Opacity(
              opacity: ((t - 0.3) / 0.7).clamp(0.0, 1.0),
              child: Text(
                'Go elsewhere.',
                style: context.text.headlineSmall!.italic.copyWith(
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Shade extends StatelessWidget {
  const _Shade();

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, 0.45, 1],
            colors: [Color(0x8C05060A), Color(0x4005060A), Color(0xE605060A)],
          ),
        ),
      ),
    );
  }
}

class _AuthButton extends StatelessWidget {
  const _AuthButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.background,
    this.foreground,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? background;
  final Color? foreground;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bg = background ?? c.surface2;
    final fg = foreground ?? c.textHigh;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      child: AnimatedOpacity(
        opacity: onPressed == null && !busy ? 0.55 : 1,
        duration: Motion.of(context).quick,
        child: Material(
          color: bg,
          shape: StadiumBorder(
            side: background == null ? BorderSide(color: context.scheme.outlineVariant) : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed == null
                ? null
                : () {
                    Haptics.tap(context);
                    onPressed!();
                  },
            child: SizedBox(
              height: 56,
              child: Center(
                child: busy
                    ? SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator.adaptive(
                          strokeWidth: 2.4,
                          valueColor: AlwaysStoppedAnimation(fg),
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 20, color: fg),
                          const SizedBox(width: Space.sm),
                          Text(
                            label,
                            style: context.text.labelLarge!.copyWith(
                              color: fg,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Sign in | New account" with a sliding thumb.
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.creating, required this.onChanged});

  final bool creating;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const segment = 112.0;
    Widget option(String label, bool value) => Semantics(
      button: true,
      selected: creating == value,
      child: InkWell(
        onTap: onChanged == null ? null : () => onChanged!(value),
        borderRadius: BorderRadius.circular(Radii.pill),
        child: SizedBox(
          width: segment,
          height: 40,
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: Motion.of(context).quick,
              style: context.text.labelLarge!.copyWith(
                fontSize: 14,
                color: creating == value ? context.scheme.onPrimary : c.textMid,
              ),
              child: Text(label),
            ),
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(Radii.pill)),
      child: Stack(
        children: [
          AnimatedPositioned(
            duration: Motion.of(context).medium,
            curve: Ease.emphasized,
            left: creating ? segment : 0,
            top: 0,
            bottom: 0,
            width: segment,
            child: DecoratedBox(
              decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(Radii.pill)),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [option('Sign in', false), option('New account', true)],
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine(this.error);

  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedSize(
      duration: Motion.of(context).medium,
      curve: Ease.emphasized,
      child: error == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: Space.md),
              child: Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(AppIcons.warning, size: 18, color: c.danger),
                    const SizedBox(width: Space.xs),
                    Expanded(
                      child: Text(error!, style: context.text.bodyMedium!.copyWith(color: c.danger)),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _DemoNote extends StatelessWidget {
  const _DemoNote();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(AppIcons.database, size: 14, color: c.textLow),
            ),
          ),
          const TextSpan(
            text: 'Demo mode: any email and a 6-character password work. Nothing leaves this device.',
          ),
        ],
      ),
      textAlign: TextAlign.center,
      style: context.text.bodySmall!.copyWith(color: c.textLow),
    );
  }
}
