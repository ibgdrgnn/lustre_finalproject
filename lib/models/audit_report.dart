import 'audit_entry.dart';

/// A single snapshot shared by the export count, preview and print job.
/// Only display fields are retained. Never export raw authentication IDs.
typedef AuditRow = ({
  DateTime time,
  String log,
  String area,
  String action,
  String subject,
  String detail,
  String admin,
});

class AuditReport {
  AuditReport({
    required this.shopName,
    required this.area,
    required String search,
    required Iterable<AuditEntry> entries,
    required Map<String, AuditCustomer> names,
  }) : searchApplied = search.trim().isNotEmpty,
       rows = [
         for (final entry in entries)
           if (entry.createdAt != null &&
               (area == 'All' || entry.change.area.label == area) &&
               entry.matches(search, customerNames: names))
             _row(entry, names),
       ];

  final String shopName;
  final String area;
  final bool searchApplied;
  final List<AuditRow> rows;

  static AuditRow _row(AuditEntry entry, Map<String, AuditCustomer> names) {
    final change = entry.change;
    final record = entry.targetId;
    final includeCode =
        (change.area == AuditArea.products && record.startsWith('PROD-')) ||
        (change.area == AuditArea.bottles && record.startsWith('BTL-'));
    return (
      time: entry.createdAt!,
      log: entry.id.startsWith('LOG-') ? entry.id : '',
      area: change.area.label,
      action: change.action,
      subject: [
        entry.displaySubject(names),
        if (includeCode) record,
      ].join('\n'),
      detail: change.detail,
      admin: entry.actorEmail.isNotEmpty
          ? entry.actorEmail
          : entry.adminId.startsWith('ADMIN-')
          ? entry.adminId
          : 'Admin',
    );
  }

  List<AuditRow> during(DateTime? start, DateTime? end) {
    if (start == null && end == null) return rows;
    final until = end == null
        ? null
        : DateTime(end.year, end.month, end.day + 1);
    return rows
        .where(
          (row) =>
              (start == null || !row.time.isBefore(start)) &&
              (until == null || row.time.isBefore(until)),
        )
        .toList();
  }
}
