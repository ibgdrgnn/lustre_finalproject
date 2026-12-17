import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/audit_entry.dart';
import '../services/admin_repository.dart';
import '../widgets/admin_ui.dart';
import '../widgets/audit_export_sheet.dart';

extension _AreaStyle on AuditArea {
  (IconData, Color) get style => switch (this) {
    AuditArea.orders => (Icons.receipt_long_outlined, rrAlertBlue),
    AuditArea.refunds => (Icons.currency_exchange_rounded, rrAlertAmber),
    AuditArea.products => (Icons.inventory_2_outlined, const Color(0xFF68458B)),
    AuditArea.bottles => (Icons.recycling_rounded, rrDeepGreen),
    AuditArea.customers => (
      Icons.manage_accounts_outlined,
      const Color(0xFF9B4558),
    ),
    AuditArea.settings => (Icons.storefront_outlined, const Color(0xFF526781)),
  };
}

class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({
    super.key,
    required this.repository,
    required this.onBack,
  });
  final AdminRepository repository;
  final VoidCallback onBack;

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  static const _pageSize = 50;
  int _limit = _pageSize;
  final _search = TextEditingController();
  String _filter = 'All';
  late Stream<List<AuditEntry>> _stream = widget.repository.watchAuditLog(
    limit: _limit + 1,
  );

  void _export() {
    FocusScope.of(context).unfocus();
    final area = _filter;
    final search = _search.text.trim();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => AuditExportSheet(
        load: () =>
            widget.repository.loadAuditReport(area: area, search: search),
      ),
    );
  }

  void _reload({bool older = false}) {
    setState(() {
      if (older) _limit += _pageSize;
      _stream = widget.repository.watchAuditLog(limit: _limit + 1);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<AuditEntry>>(
    stream: _stream,
    builder: (context, snapshot) {
      final all = snapshot.data ?? const <AuditEntry>[];
      if (!all.any((e) => e.change.area == AuditArea.customers)) {
        return _buildLog(context, snapshot, const {});
      }
      return StreamBuilder<Map<String, AuditCustomer>>(
        stream: _customerNames,
        builder: (context, names) =>
            _buildLog(context, snapshot, names.data ?? const {}),
      );
    },
  );

  // Resolve both existing and new entries without copying profile data into
  // permanent audit records. Share one listener across the page and searches.
  late final _customerNames = widget.repository.watchCustomerNames();

  Widget _buildLog(
    BuildContext context,
    AsyncSnapshot<List<AuditEntry>> snapshot,
    Map<String, AuditCustomer> customerNames,
  ) {
    final all = snapshot.data ?? const <AuditEntry>[];
    final entries = all.take(_limit);
    final matches = entries
        .where((e) => e.matches(_search.text, customerNames: customerNames))
        .toList();
    final visible = matches
        .where((e) => _filter == 'All' || e.change.area.label == _filter)
        .toList();
    final dates = MaterialLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
      children: [
        ShopHeading(
          'Audit log',
          eyebrow: 'Shop admin',
          onBack: widget.onBack,
          action: all.isEmpty || snapshot.hasError
              ? null
              : FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  onPressed: _export,
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                  label: const Text('Export PDF'),
                ),
        ),
        if (snapshot.hasError) ...[
          const Text(
            'Could not load the audit log. Check your connection and admin access.',
          ),
          TextButton.icon(
            onPressed: () => _reload(),
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ] else if (!snapshot.hasData) ...[
          const Center(child: CircularProgressIndicator()),
        ] else if (all.isEmpty) ...[
          const SizedBox(height: 44),
          const Icon(Icons.history_rounded, color: rrGreen, size: 48),
          const SizedBox(height: 12),
          const Text(
            'No changes yet',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: rrInk,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Changes saved by admins will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: rrMuted),
          ),
        ] else ...[
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search name, action, ID or admin',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(_search.clear),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          ShopFilters(
            selected: _filter,
            counts: {
              'All': matches.length,
              for (final area in AuditArea.values)
                area.label: matches
                    .where((entry) => entry.change.area == area)
                    .length,
            },
            iconFor: (label) => label == 'All'
                ? Icons.apps_rounded
                : AuditArea.values.firstWhere((a) => a.label == label).style.$1,
            onSelected: (label) => setState(() => _filter = label),
          ),
          if (all.length > _limit)
            Text(
              'Showing matches in the latest $_limit changes',
              style: const TextStyle(color: rrMuted, fontSize: 12),
            ),
          if (visible.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(
                child: Text(
                  'No matching changes',
                  style: TextStyle(color: rrMuted),
                ),
              ),
            ),
          for (var i = 0; i < visible.length; i++) ...[
            if (i == 0 ||
                !DateUtils.isSameDay(
                  visible[i].createdAt,
                  visible[i - 1].createdAt,
                ))
              Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 10),
                child: Text(
                  visible[i].createdAt == null
                      ? 'Saving…'
                      : dates.formatMediumDate(visible[i].createdAt!),
                  style: const TextStyle(
                    color: rrDeepGreen,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            _AuditCard(
              key: ObjectKey(visible[i]),
              entry: visible[i],
              subject: visible[i].displaySubject(customerNames),
            ),
          ],
          if (snapshot.connectionState == ConnectionState.waiting)
            const Center(child: CircularProgressIndicator())
          else if (all.length > _limit)
            OutlinedButton.icon(
              onPressed: () => _reload(older: true),
              icon: const Icon(Icons.expand_more),
              label: const Text('Load older changes'),
            ),
        ],
      ],
    );
  }
}

class _AuditCard extends StatelessWidget {
  const _AuditCard({super.key, required this.entry, required this.subject});
  final String subject;
  final AuditEntry entry;

  @override
  Widget build(BuildContext context) {
    final change = entry.change;
    final (icon, color) = change.area.style;
    final time = entry.createdAt;
    return Card(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        shape: const Border(),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        title: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: color.withValues(alpha: .10),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    [
                      if (entry.id.startsWith('LOG-')) entry.id,
                      change.area.label,
                      if (time != null)
                        TimeOfDay.fromDateTime(time).format(context),
                    ].join(' · '),
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    change.action,
                    style: const TextStyle(
                      color: rrInk,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (subject != change.action)
                Text(
                  subject,
                  style: const TextStyle(
                    color: rrInk,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              const SizedBox(height: 3),
              Text(
                change.detail,
                style: const TextStyle(color: rrMuted, fontSize: 13),
              ),
              const SizedBox(height: 6),
              Text(
                'By ${entry.actor}',
                style: const TextStyle(color: rrMuted, fontSize: 12),
              ),
            ],
          ),
        ),
        children: [
          const Divider(),
          if (change.area != AuditArea.customers)
            SelectableText(
              'Record ID: ${entry.targetId}\nAdmin ID: ${entry.adminId}',
              style: const TextStyle(fontSize: 12, color: rrInk),
            ),
          if (time != null)
            Text(
              MaterialLocalizations.of(context).formatFullDate(time),
              style: const TextStyle(color: rrMuted, fontSize: 12),
            ),
        ],
      ),
    );
  }
}
