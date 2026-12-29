/// Notification routing contains opaque IDs only, never private preview data.
class NotificationActivity {
  static Map<String, dynamic>? parse(Map<String, dynamic> data) {
    final kind = data['kind'], id = data['resource_id'];
    if (kind != 'message' ||
        id is! String ||
        !RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
        ).hasMatch(id)) {
      return null;
    }
    final recipient = data['recipient_id'];
    if (recipient != null && (recipient is! String ||
        !RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(recipient))) {
      return null;
    }
    return {
      'kind': kind,
      'resource_id': id,
      'recipient_id': ?recipient,
    };
  }

  static String tag(Map<String, dynamic> activity) => '${activity['kind']}:${activity['resource_id']}';
  static String body(Map<String, dynamic> activity) =>
      activity['kind'] == 'message' ? 'New update arrived' : 'New activity';
}
