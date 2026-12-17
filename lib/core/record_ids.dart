/// Stable Firestore names. Never include personal details in document paths.
abstract final class RecordIds {
  static String _number(String prefix, int n) {
    if (n < 1) throw ArgumentError.value(n, 'n');
    return '$prefix-${n.toString().padLeft(4, '0')}';
  }

  static String customer(int sequence) => _number('CUST', sequence);
  static String newOrder(int sequence) => _number('ORD', sequence);
  static String newBottle(int sequence) => _number('BTL', sequence);

  static String profileCode(Map<String, dynamic> profile) =>
      profile['customerCode'] as String? ?? '';

  static String order(String id) {
    if (id.startsWith('ORD-')) return id;
    return 'RR-${id.substring(0, id.length > 7 ? 7 : id.length).toUpperCase()}';
  }

  static String product(int sequence) => _number('PROD', sequence);
  static String audit(int sequence) => _number('LOG', sequence);
}
