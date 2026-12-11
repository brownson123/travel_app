import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/design/tokens.dart';
import '../models/booking.dart';
import '../models/trip.dart';

/// Local notifications before a trip: a nudge a week out and one the day
/// before, both at 9am in the traveller's own time zone.
class ReminderService {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _pluginReady;
  Future<void>? _zonesReady;
  void Function(String route)? _onOpen;

  /// Notifications are scheduled on phones and tablets only.
  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

  /// Calls [onOpen] with a reminder's route when it is tapped, including the
  /// tap that launched the app. Asks for no permissions.
  Future<void> listen(void Function(String route) onOpen) async {
    if (!supported) return;
    _onOpen = onOpen;
    try {
      await _initPlugin();
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final route = launch?.notificationResponse?.payload;
      if ((launch?.didNotificationLaunchApp ?? false) && route != null) _open(route);
    } catch (e) {
      // Reminders are a nicety; never let them stop the app starting.
      debugPrint('Reminders unavailable: $e');
    }
  }

  void _open(String route) {
    if (route.startsWith('/')) _onOpen?.call(route);
  }

  Future<void> _initPlugin() => _pluginReady ??= _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@drawable/ic_notification'),
      // Permission is asked for when reminders are first turned on, not
      // at launch.
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ),
    onDidReceiveNotificationResponse: (response) {
      final route = response.payload;
      if (route != null) _open(route);
    },
  );

  /// The time zone database is only loaded when something is scheduled; it
  /// takes a noticeable moment on older phones.
  Future<void> _initZones() => _zonesReady ??= () async {
    tzdata.initializeTimeZones();
    try {
      final local = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(local.identifier));
    } on Object {
      // Unknown zone: stay on UTC rather than fail to remind at all.
    }
  }();

  /// Schedules the reminders, asking for permission first. Returns false if
  /// the platform can't schedule them or the traveller said no.
  Future<bool> schedule({required Booking booking, required Trip trip}) async {
    if (!supported) return false;
    await Future.wait([_initPlugin(), _initZones()]);
    if (!await _requestPermission()) return false;

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'trip_reminders',
        'Trip reminders',
        channelDescription: 'Nudges in the week before a trip',
        importance: Importance.high,
        priority: Priority.high,
        color: Brand.terracotta,
      ),
      iOS: DarwinNotificationDetails(),
    );
    final start = tz.TZDateTime(tz.local, booking.start.year, booking.start.month, booking.start.day, 9);
    final now = tz.TZDateTime.now(tz.local);
    final nudges = [
      (
        start.subtract(const Duration(days: 7)),
        'One week until ${trip.place}',
        'Time to start packing for ${trip.title}. Your list is in Elsewhere.',
      ),
      (
        start.subtract(const Duration(days: 1)),
        'Tomorrow: ${trip.place}',
        'Passport, chargers, adapter. Your trip pass is ready when you are.',
      ),
    ];
    for (final (i, (at, title, body)) in nudges.indexed) {
      if (at.isBefore(now)) continue;
      await _plugin.zonedSchedule(
        id: _id(booking, i),
        scheduledDate: at,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: body,
        payload: '/trips/${booking.id}',
      );
    }
    return true;
  }

  Future<void> cancel(Booking booking) async {
    if (!supported) return;
    await _initPlugin();
    for (var i = 0; i < 2; i++) {
      await _plugin.cancel(id: _id(booking, i));
    }
  }

  Future<bool> _requestPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? true;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(alert: true, badge: true, sound: true) ?? false;
  }

  /// Stable across launches (unlike [String.hashCode]), so reminders can be
  /// cancelled later. FNV-1a, trimmed to leave room for the nudge index.
  static int _id(Booking booking, int nudge) {
    var hash = 0x811c9dc5;
    for (final unit in booking.id.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return (hash & 0x0fffffff) * 4 + nudge;
  }
}

final reminderServiceProvider = Provider<ReminderService>((ref) => ReminderService());
