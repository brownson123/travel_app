import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/design/icons.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/trip.dart';
import '../../../data/providers.dart';
import '../../../data/services/weather_service.dart';

IconData skyIcon(Sky sky, {bool day = true}) => switch (sky) {
      Sky.clear => day ? PhosphorIconsFill.sun : PhosphorIconsFill.moon,
      Sky.partly => day ? PhosphorIconsFill.cloudSun : PhosphorIconsFill.cloudMoon,
      Sky.cloudy => PhosphorIconsFill.cloud,
      Sky.fog => PhosphorIconsFill.cloudFog,
      Sky.drizzle || Sky.rain => PhosphorIconsFill.cloudRain,
      Sky.snow => PhosphorIconsFill.cloudSnow,
      Sky.storm => PhosphorIconsFill.cloudLightning,
    };

Color skyTint(BuildContext context, Sky sky, {bool day = true}) {
  final c = context.colors;
  return switch (sky) {
    Sky.clear || Sky.partly => day ? c.accent : c.textMid,
    Sky.drizzle || Sky.rain || Sky.storm => c.lagoon,
    _ => c.textMid,
  };
}

/// "Right now in Kyoto": live conditions, the local time (ticking), and the
/// week ahead, from Open-Meteo.
class WeatherCard extends ConsumerWidget {
  const WeatherCard({super.key, required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final forecast = ref.watch(forecastProvider(trip.id));
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(Space.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.lg),
        border: Border.all(color: context.scheme.outlineVariant),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.surface2, c.surface1],
        ),
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 300),
        curve: Ease.emphasized,
        alignment: Alignment.topCenter,
        child: switch (forecast) {
          AsyncData(:final value) => _Loaded(trip: trip, forecast: value),
          AsyncError() => _Failed(onRetry: () => ref.invalidate(forecastProvider(trip.id))),
          _ => const _Loading(),
        },
      ),
    );
  }
}

class _Loaded extends ConsumerWidget {
  const _Loaded({required this.trip, required this.forecast});

  final Trip trip;
  final Forecast forecast;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final now = forecast.now;
    final c = context.colors;
    final city = trip.place.split(RegExp(r' & |, ')).first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Eyebrow('Right now in $city')),
            _LocalClock(offset: forecast.utcOffset),
          ],
        ),
        const SizedBox(height: Space.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(skyIcon(now.sky, day: now.isDay), size: 54, color: skyTint(context, now.sky, day: now.isDay)),
            const SizedBox(width: Space.md),
            Text(
              units.temp(now.temperature),
              style: TextStyle(
                fontFamily: AppType.sans,
                fontWeight: FontWeight.w600,
                fontSize: 52,
                height: 1,
                letterSpacing: -2,
                color: c.textHigh,
              ),
            ),
            const SizedBox(width: Space.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(now.sky.label, style: context.text.titleMedium),
                  Text('Feels like ${units.temp(now.feelsLike)}', style: context.text.bodySmall),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.md),
        Wrap(
          spacing: Space.lg,
          runSpacing: Space.xs,
          children: [
            IconLabel(AppIcons.wind, units.wind(now.windKmh)),
            IconLabel(AppIcons.drop, '${now.humidity}% humidity'),
          ],
        ),
        const SizedBox(height: Space.lg),
        Divider(color: context.scheme.outlineVariant),
        const SizedBox(height: Space.md),
        SizedBox(
          height: 92,
          child: Row(
            children: [
              for (final day in forecast.days.take(7))
                Expanded(child: _Day(day: day, units: units)),
            ],
          ),
        ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.day, required this.units});

  final WeatherDay day;
  final Units units;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = DateFormat('E').format(day.date).substring(0, 2);
    return Semantics(
      label: '${DateFormat('EEEE').format(day.date)}: ${day.sky.label}, '
          'high ${units.temp(day.high)}, low ${units.temp(day.low)}, ${day.rainChance}% chance of rain',
      excludeSemantics: true,
      child: Column(
        children: [
          Text(label, style: context.text.labelMedium!.copyWith(color: c.textMid)),
          const SizedBox(height: 8),
          Icon(skyIcon(day.sky), size: 22, color: skyTint(context, day.sky)),
          const SizedBox(height: 8),
          Text(units.temp(day.high), style: context.text.labelLarge!.copyWith(fontSize: 14).tabular),
          Text(units.temp(day.low), style: context.text.labelMedium!.copyWith(color: c.textLow).tabular),
        ],
      ),
    );
  }
}

/// The destination's wall-clock time, ticking.
class _LocalClock extends ConsumerWidget {
  const _LocalClock({required this.offset});

  final Duration offset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final local = now.toUtc().add(offset);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(AppIcons.clock, size: 15, color: context.colors.textMid),
        const SizedBox(width: 5),
        Text(
          DateFormat('HH:mm').format(local),
          style: context.text.labelLarge!.copyWith(fontSize: 14).tabular,
        ),
      ],
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Skeleton(width: 140, height: 12),
          SizedBox(height: Space.lg),
          Row(children: [
            Skeleton(width: 54, height: 54, radius: 27),
            SizedBox(width: Space.md),
            Skeleton(width: 90, height: 44),
          ]),
          SizedBox(height: Space.lg),
          Skeleton(height: 80, radius: 12),
        ],
      );
}

class _Failed extends StatelessWidget {
  const _Failed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(AppIcons.warning, color: context.colors.textMid),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Text('Live weather isn\'t available right now.', style: context.text.bodyMedium),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      );
}
