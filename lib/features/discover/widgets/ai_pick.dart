import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/router.dart';
import '../../../core/design/icons.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/photo.dart';
import '../../../core/widgets/pressable.dart';
import '../../../data/firebase/gemini_advisor.dart';
import '../../../data/providers.dart';

/// Gemini's current suggestion. Asked for once per account and launch, then
/// only when the traveller wants another, to stay inside the free quota.
class AiPickController extends AsyncNotifier<Recommendation> {
  final _shown = <String>{};

  @override
  Future<Recommendation> build() {
    ref.watch(currentUserProvider.select((u) => u?.uid));
    return _next();
  }

  Future<void> another() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_next);
  }

  Future<Recommendation> _next() async {
    try {
      final catalog = ref.read(catalogProvider);
      final saved = await ref.read(wishlistProvider.future);
      if (_shown.length >= catalog.trips.length - saved.length) _shown.clear();
      final pick = await GeminiAdvisor(catalog).recommend(saved: saved, shown: _shown);
      _shown.add(pick.trip.id);
      return pick;
    } catch (e) {
      debugPrint('Gemini pick: $e');
      rethrow;
    }
  }
}

final aiPickProvider = AsyncNotifierProvider<AiPickController, Recommendation>(
  AiPickController.new,
  // Each retry would spend quota; the card has a button instead.
  retry: (_, _) => null,
);

/// "Kyoto, Japan would be an awesome place to visit, because…", with links to
/// what people say about it. Needs Firebase and App Check, so demo mode and the
/// web leave it out.
class AiPick extends ConsumerWidget {
  const AiPick({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (kIsWeb || ref.watch(backendModeProvider) != BackendMode.firebase) return const SizedBox.shrink();
    final pick = ref.watch(aiPickProvider);
    return MaxWidth(
      maxWidth: 1240,
      child: Padding(
        padding: EdgeInsets.fromLTRB(context.gutter, Space.xxxl, context.gutter, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(eyebrow: 'Suggested by Gemini', title: 'How about this one?'),
            const SizedBox(height: Space.md),
            Container(
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: context.colors.surface1,
                borderRadius: BorderRadius.circular(Radii.lg),
                border: Border.all(color: context.scheme.outlineVariant),
              ),
              child: switch (pick) {
                AsyncLoading() => const _Waiting(),
                AsyncData(:final value) => _Pick(value),
                AsyncError() => const _Failed(),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Pick extends ConsumerWidget {
  const _Pick(this.pick);

  final Recommendation pick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = pick.trip;
    final where = '${trip.place}, ${trip.country}';
    final search = '$where travel';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Pressable(
          onTap: () => openTrip(context, trip.id),
          semanticLabel: 'Open ${trip.title}, $where',
          child: SizedBox(height: 220, width: double.infinity, child: Photo(trip.hero)),
        ),
        Padding(
          padding: const EdgeInsets.all(Space.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: where,
                      style: TextStyle(color: context.colors.accent, fontWeight: FontWeight.w600),
                    ),
                    TextSpan(text: ' would be an awesome place to visit, because ${pick.reason}'),
                  ],
                ),
                style: context.text.bodyLarge!.copyWith(height: 1.45),
              ),
              const SizedBox(height: Space.lg),
              Text('See what people have to say about it', style: context.text.labelLarge),
              const SizedBox(height: Space.sm),
              Wrap(
                spacing: Space.xs,
                runSpacing: Space.xs,
                children: [
                  PillButton(
                    label: 'Reddit',
                    icon: AppIcons.reddit,
                    onPressed: () => _open(context, Uri.https('www.reddit.com', '/search/', {'q': search})),
                  ),
                  PillButton(
                    label: 'Facebook',
                    icon: AppIcons.facebook,
                    onPressed: () =>
                        _open(context, Uri.https('www.facebook.com', '/search/posts/', {'q': search})),
                  ),
                  PillButton(
                    label: 'Another idea',
                    icon: AppIcons.shuffle,
                    onPressed: () => ref.read(aiPickProvider.notifier).another(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  static Future<void> _open(BuildContext context, Uri url) async {
    final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Couldn’t open ${url.host}')));
    }
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Finding a trip for you',
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Skeleton(width: double.infinity, height: 220, radius: 0),
        Padding(
          padding: EdgeInsets.all(Space.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.sm,
            children: [
              Skeleton(width: double.infinity),
              Skeleton(width: double.infinity),
              Skeleton(width: 180),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Failed extends ConsumerWidget {
  const _Failed();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.all(Space.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Gemini couldn’t suggest a trip just now.', style: context.text.bodyLarge),
        const SizedBox(height: Space.md),
        PillButton(
          label: 'Try again',
          icon: AppIcons.reset,
          onPressed: () => ref.read(aiPickProvider.notifier).another(),
        ),
      ],
    ),
  );
}
