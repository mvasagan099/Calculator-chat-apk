import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calculator_messenger/core/security/lock_controller.dart';
import 'package:calculator_messenger/core/services/device_settings.dart';
import 'package:calculator_messenger/features/notifications/notification_service.dart';
import 'lock_biometric_test.dart' show ImmediatePinVault;

class RecordingNotifications implements FlutterLocalNotificationsPlugin {
  final shown = <Map<String, dynamic>>[];
  final channels = <AndroidNotificationChannel>[];

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails,
    String? payload,
  }) async {
    shown.add({
      'id': id,
      'title': title,
      'body': body,
      'details': notificationDetails,
      'payload': payload,
    });
  }

  @override
  Future<void> cancelAll() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #resolvePlatformSpecificImplementation) {
      return FakeAndroidNotifications(channels);
    }
    throw UnsupportedError('Unexpected call: ${invocation.memberName}');
  }
}

class FakeAndroidNotifications
    implements AndroidFlutterLocalNotificationsPlugin {
  FakeAndroidNotifications(this.channels);
  final List<AndroidNotificationChannel> channels;

  @override
  Future<void> createNotificationChannel(
      AndroidNotificationChannel channel) async {
    channels.add(channel);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #resolvePlatformSpecificImplementation) {
      return FakeAndroidNotifications(channels);
    }
    throw UnsupportedError('Unexpected call: ${invocation.memberName}');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecordingNotifications local;
  late SharedPreferences prefs;
  late LockController lock;
  late DeviceSettings settings;

  setUp(() async {
    local = RecordingNotifications();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    lock = LockController(ImmediatePinVault());
    settings = DeviceSettings(prefs, lock);
  });

  tearDown(() {
    lock.dispose();
  });

  group('DeviceSettings notification privacy', () {
    test('defaults to generic privacy', () {
      expect(settings.notificationPrivacy, NotificationPrivacy.generic);
    });

    test('updates and persists detailed and silent settings', () async {
      await settings.setNotificationPrivacy(NotificationPrivacy.detailed);
      expect(settings.notificationPrivacy, NotificationPrivacy.detailed);

      await settings.setNotificationPrivacy(NotificationPrivacy.silent);
      expect(settings.notificationPrivacy, NotificationPrivacy.silent);
    });
  });

  group('NotificationService privacy integration', () {
    test('bindSettings links privacy configuration to NotificationService', () {
      final notifService = NotificationService(local: local, settings: settings);
      expect(notifService.privacy, NotificationPrivacy.generic);

      settings.setNotificationPrivacy(NotificationPrivacy.detailed);
      expect(notifService.privacy, NotificationPrivacy.detailed);

      settings.setNotificationPrivacy(NotificationPrivacy.silent);
      expect(notifService.privacy, NotificationPrivacy.silent);
    });
  });
}
