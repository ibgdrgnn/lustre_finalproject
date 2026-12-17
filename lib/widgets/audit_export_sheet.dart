import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../core/app_colors.dart';
import '../models/audit_report.dart';
import '../services/report_pdf_service.dart';

class AuditExportSheet extends StatefulWidget {
  const AuditExportSheet({super.key, required this.load});
  final Future<AuditReport> Function() load;

  @override
  State<AuditExportSheet> createState() => _AuditExportSheetState();
}

class _AuditExportSheetState extends State<AuditExportSheet> {
  late Future<AuditReport> _report = _load();
  Future<AuditReport> _load() =>
      widget.load().timeout(const Duration(seconds: 30));
  String _period = 'All time';
  DateTimeRange? _range;
  bool _busy = false;
  String? _error;
  Uint8List? _bytes;
  String? _filename;

  void _select(String period, DateTimeRange? range) {
    setState(() {
      _period = period;
      _range = range;
      _bytes = null;
      _error = null;
    });
  }

  void _preset(String period) {
    final today = DateUtils.dateOnly(DateTime.now());
    final start = switch (period) {
      'Today' => today,
      'This week' => DateUtils.addDaysToDate(today, 1 - today.weekday),
      'This month' => DateTime(today.year, today.month),
      _ => null,
    };
    _select(
      period,
      start == null ? null : DateTimeRange(start: start, end: today),
    );
  }

  Future<void> _chooseDates(AuditReport report) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(
        report.rows.isEmpty ? now.year : report.rows.last.time.year,
      ),
      lastDate: now,
      initialDateRange: _period == 'Custom' ? _range : null,
      helpText: 'Audit log dates',
    );
    if (picked != null && mounted) _select('Custom', picked);
  }

  Future<void> _export(
    AuditReport report,
    List<AuditRow> rows, {
    required bool preview,
  }) async {
    if (_busy || rows.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_bytes == null) {
        final now = DateTime.now();
        _bytes = await ReportPdfService.buildAuditPdf(
          report: report,
          rows: rows,
          start: _range?.start,
          end: _range?.end,
          generatedAt: now,
        );
        final date = now.toIso8601String().substring(0, 10).replaceAll('-', '');
        _filename = 'RefillRonda_audit_log_$date.pdf';
      }
      if (!mounted) return;
      final bytes = _bytes!;
      if (preview) {
        await ReportPdfService.previewPdf(
          context: context,
          title: 'Audit Log',
          fileName: _filename!,
          format: PdfPageFormat.a4.landscape,
          build: (_) => bytes,
        );
      } else {
        await Printing.layoutPdf(
          name: _filename!,
          format: PdfPageFormat.a4.landscape,
          onLayout: (_) => bytes,
        );
      }
    } catch (_) {
      _error = 'Could not open the audit PDF. Please try again.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const CircleAvatar(
                backgroundColor: rrMint,
                foregroundColor: rrDeepGreen,
                child: Icon(Icons.picture_as_pdf_outlined),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Export audit log',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              CloseButton(onPressed: () => Navigator.pop(context)),
            ],
          ),
          const SizedBox(height: 16),
          FutureBuilder<AuditReport>(
            future: _report,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              if (snapshot.hasError) {
                return Column(
                  children: [
                    const Text(
                      'Could not load the full audit log. Check your connection and admin access.',
                      style: TextStyle(color: rrAlertRed),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try again'),
                      onPressed: () => setState(() => _report = _load()),
                    ),
                  ],
                );
              }
              return _options(snapshot.requireData);
            },
          ),
        ],
      ),
    ),
  );

  Widget _options(AuditReport report) {
    final rows = report.during(_range?.start, _range?.end);
    final enabled = !_busy && rows.isNotEmpty;
    final dates = MaterialLocalizations.of(context);
    final custom = _period == 'Custom';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: rrMint,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                rows.isEmpty
                    ? 'No matching changes'
                    : '${rows.length} ${rows.length == 1 ? "change" : "changes"} in this PDF',
                style: const TextStyle(
                  color: rrDeepGreen,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                [
                  report.area == 'All' ? 'All categories' : report.area,
                  if (report.searchApplied) 'Current search',
                  'Full history within period',
                ].join(' · '),
                style: const TextStyle(color: rrMuted, fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Reporting period',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final label in [
              'All time',
              'Today',
              'This week',
              'This month',
            ])
              ChoiceChip(
                label: Text(label),
                selected: _period == label,
                selectedColor: rrGreen,
                labelStyle: TextStyle(
                  color: _period == label ? Colors.white : rrDeepGreen,
                  fontWeight: FontWeight.w600,
                ),
                showCheckmark: false,
                onSelected: _busy ? null : (_) => _preset(label),
              ),
          ],
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _busy ? null : () => _chooseDates(report),
            icon: const Icon(Icons.date_range_outlined, size: 19),
            label: Text(
              custom
                  ? '${dates.formatShortDate(_range!.start)} – ${dates.formatShortDate(_range!.end)}'
                  : 'Custom date range',
            ),
          ),
        ),
        const Divider(height: 24),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_error!, style: const TextStyle(color: rrAlertRed)),
          ),
        if (_busy)
          const LinearProgressIndicator()
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final preview = OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 12,
                  ),
                  side: const BorderSide(color: rrGreen, width: 1.5),
                ),
                icon: const Icon(Icons.visibility_outlined, size: 18),
                label: const Text('Preview PDF'),
                onPressed: enabled
                    ? () => _export(report, rows, preview: true)
                    : null,
              );
              final print = FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 12,
                  ),
                ),
                icon: const Icon(Icons.print_outlined, size: 18),
                label: const Text('Print / Save PDF'),
                onPressed: enabled
                    ? () => _export(report, rows, preview: false)
                    : null,
              );
              if (constraints.maxWidth <
                  MediaQuery.textScalerOf(context).scale(14) * 23) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [preview, const SizedBox(height: 8), print],
                );
              }
              return Row(
                children: [
                  Expanded(child: preview),
                  const SizedBox(width: 10),
                  Expanded(child: print),
                ],
              );
            },
          ),
      ],
    );
  }
}
