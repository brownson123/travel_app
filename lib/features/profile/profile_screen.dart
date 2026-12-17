import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoDialogAction, CupertinoTextField;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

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
import '../../core/widgets/common.dart';
import '../../data/firebase/firestore_repositories.dart';
import '../../data/models/booking.dart';
import '../../data/models/user.dart';
import '../../data/providers.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/services/reminder_service.dart';
import '../trips/trip_actions.dart';
import 'widgets/settings_widgets.dart';

final _versionProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return info.buildNumber.isEmpty ? info.version : '${info.version} (${info.buildNumber})';
});

const _currencyNames = {
  Currency.usd: 'US dollar',
  Currency.eur: 'Euro',
  Currency.gbp: 'British pound',
  Currency.ngn: 'Nigerian naira',
  Currency.jpy: 'Japanese yen',
  Currency.cad: 'Canadian dollar',
  Currency.aud: 'Australian dollar',
};

/// Who you are, what you've got going on, and every setting: theme, money,
/// units, reminders, motion, credits and the account itself.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _scroll = ScrollController();
  bool _working = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _say(String message) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _open(String url) async {
    final opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!opened && mounted) _say('Couldn’t open $url');
  }

  /// Reminders are notifications on this device, so they go when the
  /// account does.
  Future<void> _cancelReminders() async {
    final service = ref.read(reminderServiceProvider);
    if (!service.supported) return;
    for (final booking in ref.read(bookingsProvider).value ?? const <Booking>[]) {
      if (booking.reminders) await service.cancel(booking);
    }
  }

  Future<void> _busy(Future<void> Function() action) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await action();
    } on AuthFailure catch (e) {
      _say(e.message);
    } catch (e) {
      _say('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _pickCurrency() async {
    final current = ref.read(settingsProvider).currency;
    final picked = await showAppSheet<Currency>(
      context,
      builder: (context, _) => _CurrencySheet(selected: current),
    );
    if (picked != null) ref.read(settingsProvider.notifier).update((s) => s.copyWith(currency: picked));
  }

  Future<void> _editName(AppUser user) async {
    final name = await showAdaptiveDialog<String>(
      context: context,
      builder: (context) => _NameDialog(initial: user.name),
    );
    if (name == null || name.trim().isEmpty || name.trim() == user.name) return;
    await _busy(() => ref.read(authRepositoryProvider).updateName(name));
  }

  Future<void> _signOut(AppUser user) async {
    if (user.isGuest) {
      final ok = await confirmDialog(
        context,
        title: 'Sign out of the guest account?',
        message:
            'Guest trips aren’t kept anywhere else, so signing out deletes them. '
            'Make an account first to keep them.',
        confirmLabel: 'Sign out',
        cancelLabel: 'Cancel',
        destructive: true,
      );
      if (!ok) return;
    }
    await _busy(() async {
      await _cancelReminders();
      final auth = ref.read(authRepositoryProvider);
      if (user.isGuest) {
        await ref.read(userDataRepositoryProvider).deleteAll(user.uid);
        try {
          await auth.deleteAccount();
        } on AuthFailure {
          await auth.signOut();
        }
      } else {
        await auth.signOut();
      }
    });
  }

  Future<void> _deleteAccount(AppUser user) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete your account?',
      message:
          'This deletes your account and everything in it: bookings, saved trips and plans. '
          'It can’t be undone.',
      confirmLabel: 'Delete',
      cancelLabel: 'Cancel',
      destructive: true,
    );
    if (!ok) return;
    Haptics.heavy();
    await _busy(() async {
      ref.read(authRepositoryProvider).checkCanDelete();
      await _cancelReminders();
      await ref.read(userDataRepositoryProvider).deleteAll(user.uid);
      await ref.read(authRepositoryProvider).deleteAccount();
    });
  }

  Future<void> _resetDemo(AppUser user) async {
    final ok = await confirmDialog(
      context,
      title: 'Reset demo data?',
      message: 'Clears saved trips, bookings and plans on this device. Your account stays.',
      confirmLabel: 'Reset',
      cancelLabel: 'Cancel',
      destructive: true,
    );
    if (!ok) return;
    await _busy(() async {
      await _cancelReminders();
      await ref.read(userDataRepositoryProvider).deleteAll(user.uid);
      _say('Demo data cleared.');
    });
  }

  Future<void> _publishCatalog() async {
    final catalog = ref.read(catalogProvider);
    final ok = await confirmDialog(
      context,
      title: 'Publish the catalog?',
      message:
          'Uploads the ${catalog.trips.length} bundled trips, the collections and the scene photos '
          'to Firestore, replacing what’s there.',
      confirmLabel: 'Publish',
      cancelLabel: 'Cancel',
    );
    if (!ok) return;
    await _busy(() async {
      final written = await FirestoreCatalogRepository().seed(catalog);
      Haptics.success();
      _say('Published $written documents.');
    });
  }

  void _licences() {
    final version = ref.read(_versionProvider).value;
    showLicensePage(
      context: context,
      applicationName: 'Elsewhere',
      applicationVersion: version,
      applicationIcon: const Padding(padding: EdgeInsets.all(Space.sm), child: BrandMark(size: 56)),
      applicationLegalese:
          'Photos from Unsplash. Weather and climate data from Open-Meteo (CC BY 4.0). '
          'Map imagery from NASA GIBS; coastlines © OpenStreetMap contributors.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    // Signed out: the router is already on its way to sign-in.
    if (user == null) return Scaffold(backgroundColor: context.colors.bg);

    final padding = MediaQuery.paddingOf(context);
    final gutter = context.gutter;
    final wide = context.windowClass.isAtLeastExpanded;
    final top = padding.top + _TopBar.height + Space.xs;

    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(user: user),
        const SizedBox(height: Space.xl),
        const _Stats(),
        if (user.isGuest) ...[const SizedBox(height: Space.xl), const _GuestCallout()],
      ],
    );
    final settings = _Settings(
      user: user,
      working: _working,
      onCurrency: _pickCurrency,
      onEditName: () => _editName(user),
      onSignOut: () => _signOut(user),
      onDelete: () => _deleteAccount(user),
      onResetDemo: () => _resetDemo(user),
      onPublish: _publishCatalog,
      onLicences: _licences,
      onOpen: _open,
    );

    final Widget body;
    if (wide) {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 400,
            child: ListView(
              physics: adaptivePhysics(context),
              padding: EdgeInsets.fromLTRB(gutter, top + Space.xl, Space.xl, padding.bottom + Space.xxl),
              children: [summary],
            ),
          ),
          VerticalDivider(width: 1, thickness: 0.8, color: context.scheme.outlineVariant),
          Expanded(
            child: ListView(
              controller: _scroll,
              physics: adaptivePhysics(context),
              padding: EdgeInsets.fromLTRB(Space.xxl, top + Space.xl, gutter, padding.bottom + Space.huge),
              children: [MaxWidth(maxWidth: 680, alignment: Alignment.topLeft, child: settings)],
            ),
          ),
        ],
      );
    } else {
      body = ListView(
        controller: _scroll,
        physics: adaptivePhysics(context),
        padding: EdgeInsets.fromLTRB(gutter, top, gutter, padding.bottom + Space.huge),
        children: [
          MaxWidth(
            maxWidth: 640,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                summary,
                const SizedBox(height: Space.xxl),
                settings,
              ],
            ),
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: context.colors.bg,
      body: Stack(
        children: [
          body,
          _TopBar(scroll: _scroll, title: user.firstName, alwaysTitled: wide),
        ],
      ),
    );
  }
}

/// Back, and the person's name once the big one has scrolled away.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.scroll, required this.title, required this.alwaysTitled});

  static const height = 56.0;

  final ScrollController scroll;
  final String title;
  final bool alwaysTitled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnimatedBuilder(
        animation: scroll,
        builder: (context, _) {
          final offset = scroll.hasClients ? scroll.offset : 0.0;
          final solid = alwaysTitled ? 1.0 : (offset / 48).clamp(0.0, 1.0);
          final titled = alwaysTitled ? 1.0 : ((offset - 120) / 40).clamp(0.0, 1.0);
          return Container(
            height: top + height,
            padding: EdgeInsets.only(top: top, left: context.gutter - Space.xs, right: context.gutter),
            decoration: BoxDecoration(
              color: c.bg.withValues(alpha: 0.94 * solid),
              border: Border(
                bottom: BorderSide(
                  color: context.scheme.outlineVariant.withValues(alpha: 0.6 * solid),
                  width: 0.6,
                ),
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => goBack(context),
                  tooltip: 'Back',
                  icon: Icon(context.isCupertino ? AppIcons.back : AppIcons.backAndroid),
                  style: IconButton.styleFrom(backgroundColor: c.surface2, fixedSize: const Size(44, 44)),
                ),
                Expanded(
                  child: Opacity(
                    opacity: titled,
                    child: Text(
                      alwaysTitled ? 'Profile & settings' : title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium!.copyWith(fontSize: 17),
                    ),
                  ),
                ),
                const SizedBox(width: 44),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (providerIcon, providerLabel) = switch (user.provider) {
      'google.com' => (AppIcons.google, 'Signed in with Google'),
      'apple.com' => (AppIcons.apple, 'Signed in with Apple'),
      'password' => (AppIcons.envelope, 'Signed in with email'),
      'guest' => (AppIcons.user, 'Guest'),
      _ => (AppIcons.database, 'Demo account'),
    };
    return Column(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: c.accent.withValues(alpha: context.isDark ? 0.32 : 0.18),
                blurRadius: 44,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Avatar(initials: user.initials, size: 96),
        ).popIn(context),
        const SizedBox(height: Space.md),
        Text(
          user.name,
          textAlign: TextAlign.center,
          style: context.text.displaySmall,
        ).entrance(context, index: 1),
        const SizedBox(height: Space.xxs),
        if (user.email != null)
          Text(
            user.email!,
            textAlign: TextAlign.center,
            style: context.text.bodyMedium!.copyWith(color: c.textMid),
          ).entrance(context, index: 2),
        const SizedBox(height: Space.sm),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: 6),
          decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(Radii.pill)),
          child: IconLabel(providerIcon, providerLabel),
        ).entrance(context, index: 3),
      ],
    );
  }
}

class _Stats extends ConsumerWidget {
  const _Stats();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = (ref.watch(bookingsProvider).value ?? const <Booking>[]).where((b) => !b.isCancelled);
    final saved = ref.watch(wishlistProvider).value?.length ?? 0;
    final days = bookings.fold<int>(0, (sum, b) => sum + b.end.difference(b.start).inDays + 1);
    final c = context.colors;

    Widget stat(int value, String label) => Expanded(
      child: Semantics(
        label: '$value $label',
        excludeSemantics: true,
        child: Column(
          children: [
            Text('$value', style: context.text.displaySmall!.tabular),
            const SizedBox(height: 2),
            Text(label, style: context.text.bodySmall!.copyWith(color: c.textMid)),
          ],
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(vertical: Space.lg),
      decoration: BoxDecoration(
        color: c.surface1,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: context.scheme.outlineVariant.withValues(alpha: 0.5), width: 0.8),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            stat(bookings.length, bookings.length == 1 ? 'trip booked' : 'trips booked'),
            VerticalDivider(width: 1, thickness: 0.6, color: context.scheme.outlineVariant),
            stat(saved, 'saved'),
            VerticalDivider(width: 1, thickness: 0.6, color: context.scheme.outlineVariant),
            stat(days, days == 1 ? 'day away' : 'days away'),
          ],
        ),
      ),
    ).entrance(context, index: 4);
  }
}

class _GuestCallout extends StatelessWidget {
  const _GuestCallout();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(1.4),
      decoration: BoxDecoration(gradient: Brand.sunset, borderRadius: BorderRadius.circular(Radii.md)),
      child: Container(
        padding: const EdgeInsets.all(Space.lg),
        decoration: BoxDecoration(
          color: Color.alphaBlend(c.accent.withValues(alpha: 0.07), c.surface1),
          borderRadius: BorderRadius.circular(Radii.md - 1.4),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Eyebrow('You’re a guest', color: c.accent),
            const SizedBox(height: Space.xs),
            Text('Keep your trips.', style: context.text.headlineMedium),
            const SizedBox(height: Space.xs),
            Text(
              'Make an account to keep what you’ve saved and booked, on any device. It all comes with you.',
              style: context.text.bodyMedium!.copyWith(color: c.textMid),
            ),
            const SizedBox(height: Space.lg),
            SunsetButton(
              label: 'Make an account',
              icon: AppIcons.user,
              onPressed: () => context.push('/sign-in?upgrade=1&next=/profile'),
            ),
          ],
        ),
      ),
    ).entrance(context, index: 5);
  }
}

class _Settings extends ConsumerWidget {
  const _Settings({
    required this.user,
    required this.working,
    required this.onCurrency,
    required this.onEditName,
    required this.onSignOut,
    required this.onDelete,
    required this.onResetDemo,
    required this.onPublish,
    required this.onLicences,
    required this.onOpen,
  });

  final AppUser user;
  final bool working;
  final VoidCallback onCurrency;
  final VoidCallback onEditName;
  final VoidCallback onSignOut;
  final VoidCallback onDelete;
  final VoidCallback onResetDemo;
  final VoidCallback onPublish;
  final VoidCallback onLicences;
  final Future<void> Function(String url) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final demo = ref.watch(backendModeProvider) == BackendMode.demo;
    final admin = ref.watch(isAdminProvider).value ?? false;
    final c = context.colors;
    const gap = SizedBox(height: Space.xxl);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSection(
          title: 'Appearance',
          children: [
            SettingsRow(
              icon: AppIcons.palette,
              title: 'Theme',
              below: Segmented<AppThemeMode>(
                values: const [AppThemeMode.system, AppThemeMode.dark, AppThemeMode.light],
                selected: settings.themeMode,
                label: (m) => switch (m) {
                  AppThemeMode.system => 'Auto',
                  AppThemeMode.dark => 'Dark',
                  AppThemeMode.light => 'Light',
                },
                icon: (m) => switch (m) {
                  AppThemeMode.system => AppIcons.monitor,
                  AppThemeMode.dark => AppIcons.moon,
                  AppThemeMode.light => AppIcons.sun,
                },
                onChanged: (m) => controller.update((s) => s.copyWith(themeMode: m)),
              ),
            ),
            SettingsSwitch(
              icon: AppIcons.motion,
              title: 'Reduce motion',
              subtitle: 'Calmer transitions. Your device’s setting counts too.',
              value: settings.reduceMotion,
              onChanged: (on) {
                Haptics.toggle(context, on: on);
                controller.update((s) => s.copyWith(reduceMotion: on));
              },
            ),
          ],
        ),
        gap,
        SettingsSection(
          title: 'Money & units',
          footer: 'Prices are set in US dollars and converted at fixed rates, so treat them as a guide.',
          children: [
            SettingsRow(
              icon: AppIcons.money,
              title: 'Currency',
              subtitle: _currencyNames[settings.currency],
              navigates: true,
              onTap: onCurrency,
              trailing: Text(
                '${settings.currency.code} ${settings.currency.symbol}',
                style: context.text.labelLarge!.copyWith(color: c.textMid),
              ),
            ),
            SettingsRow(
              icon: AppIcons.ruler,
              title: 'Units',
              below: Segmented<bool>(
                values: const [true, false],
                selected: settings.metric,
                label: (metric) => metric ? 'Metric · °C, mm' : 'Imperial · °F, in',
                onChanged: (metric) => controller.update((s) => s.copyWith(metric: metric)),
              ),
            ),
          ],
        ),
        gap,
        SettingsSection(
          title: 'Notifications',
          children: [
            SettingsSwitch(
              icon: AppIcons.bell,
              title: 'Trip reminders',
              subtitle: 'A week before and the day before you go. Choose them per trip on its pass.',
              value: settings.notifications,
              onChanged: (on) => setAllReminders(context, ref, on),
            ),
          ],
        ),
        gap,
        SettingsSection(
          title: 'Your data',
          children: [
            if (demo) ...[
              SettingsRow(
                icon: AppIcons.database,
                title: 'Kept on this device',
                subtitle: 'Demo mode stores your account, trips and plans in this app only.',
              ),
              SettingsRow(
                icon: AppIcons.reset,
                title: 'Reset demo data',
                subtitle: 'Clears saved trips, bookings and plans.',
                destructive: true,
                onTap: working ? null : onResetDemo,
              ),
            ] else ...[
              SettingsRow(
                icon: AppIcons.cloudCheck,
                title: user.isGuest ? 'Kept with this guest account' : 'Synced with your account',
                subtitle: 'Saved trips, bookings and plans are stored in Firebase.',
              ),
              if (admin)
                SettingsRow(
                  icon: AppIcons.upload,
                  title: 'Publish catalog',
                  subtitle: 'Copy the bundled trips and collections to Firestore.',
                  onTap: working ? null : onPublish,
                  trailing: working
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                        )
                      : null,
                ),
            ],
          ],
        ),
        gap,
        SettingsSection(
          title: 'Credits',
          children: [
            SettingsRow(
              icon: AppIcons.images,
              title: 'Photos',
              subtitle: 'By photographers on Unsplash',
              navigates: true,
              onTap: () => onOpen('https://unsplash.com/?utm_source=elsewhere&utm_medium=referral'),
            ),
            SettingsRow(
              icon: AppIcons.sun,
              title: 'Weather',
              subtitle: 'Forecasts and five-year climate data from Open-Meteo',
              navigates: true,
              onTap: () => onOpen('https://open-meteo.com/'),
            ),
            SettingsRow(
              icon: AppIcons.globe,
              title: 'Maps',
              subtitle: 'NASA GIBS imagery · © OpenStreetMap contributors',
              navigates: true,
              onTap: () => onOpen('https://www.openstreetmap.org/copyright'),
            ),
            SettingsRow(
              icon: AppIcons.licence,
              title: 'Open-source licences',
              navigates: true,
              onTap: onLicences,
            ),
          ],
        ),
        gap,
        SettingsSection(
          title: 'Account',
          children: [
            if (!user.isGuest)
              SettingsRow(
                icon: AppIcons.edit,
                title: 'Name',
                subtitle: user.name,
                onTap: working ? null : onEditName,
                trailing: Text('Edit', style: context.text.labelLarge!.copyWith(color: c.accent)),
              ),
            SettingsRow(icon: AppIcons.signOut, title: 'Sign out', onTap: working ? null : onSignOut),
            if (!user.isGuest)
              SettingsRow(
                icon: AppIcons.trash,
                title: 'Delete account',
                subtitle: 'Deletes your bookings, saved trips and plans too.',
                destructive: true,
                onTap: working ? null : onDelete,
              ),
          ],
        ),
        const SizedBox(height: Space.huge),
        const _Colophon(),
      ],
    );
  }
}

class _Colophon extends ConsumerWidget {
  const _Colophon();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final version = ref.watch(_versionProvider).value;
    return Column(
      children: [
        const BrandMark(size: 36),
        const SizedBox(height: Space.sm),
        Text('Go elsewhere.', style: context.text.headlineSmall!.italic.copyWith(color: c.textMid)),
        const SizedBox(height: Space.xxs),
        Text(
          version == null ? 'Elsewhere' : 'Elsewhere $version',
          style: context.text.bodySmall!.copyWith(color: c.textLow),
        ),
      ],
    );
  }
}

class _CurrencySheet extends StatelessWidget {
  const _CurrencySheet({required this.selected});

  final Currency selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: Space.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.sm),
              child: Text('Show prices in', style: context.text.headlineSmall),
            ),
            for (final currency in Currency.values)
              ListTile(
                onTap: () {
                  Haptics.selection(context);
                  Navigator.pop(context, currency);
                },
                selected: currency == selected,
                contentPadding: const EdgeInsets.symmetric(horizontal: Space.xl),
                leading: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: currency == selected ? c.accent.withValues(alpha: 0.16) : c.surface2,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    currency.symbol,
                    style: context.text.labelLarge!.copyWith(
                      color: currency == selected ? c.accent : c.textHigh,
                      fontSize: currency.symbol.length > 1 ? 12 : 16,
                    ),
                  ),
                ),
                title: Text(_currencyNames[currency]!),
                subtitle: Text(
                  currency == Currency.usd
                      ? 'How prices are set'
                      : '\$1,000 ≈ ${currency.symbol}${_rounded(1000 * currency.perUsd)}',
                ),
                trailing: currency == selected ? Icon(AppIcons.check, color: c.accent) : null,
              ),
          ],
        ),
      ),
    );
  }

  static String _rounded(double value) {
    final digits = value.round().toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return out.toString();
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});

  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() => Navigator.pop(context, _name.text);

  @override
  Widget build(BuildContext context) {
    final cupertino = context.isCupertino;
    return AlertDialog.adaptive(
      title: const Text('Your name'),
      content: Padding(
        padding: const EdgeInsets.only(top: Space.sm),
        child: cupertino
            ? CupertinoTextField(
                controller: _name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                onSubmitted: (_) => _save(),
              )
            : TextField(
                controller: _name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                onSubmitted: (_) => _save(),
              ),
      ),
      actions: cupertino
          ? [
              CupertinoDialogAction(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
              CupertinoDialogAction(isDefaultAction: true, onPressed: _save, child: const Text('Save')),
            ]
          : [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
              TextButton(onPressed: _save, child: const Text('Save')),
            ],
    );
  }
}
