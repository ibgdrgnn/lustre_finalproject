import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:refillronda_application/core/ronda_theme.dart';
import 'package:refillronda_application/models/audit_entry.dart';
import 'package:refillronda_application/models/audit_report.dart';
import 'package:refillronda_application/screens/audit_log_screen.dart';
import 'package:refillronda_application/services/admin_repository.dart';
import 'package:refillronda_application/services/report_pdf_service.dart';

AuditEntry _entry(int i, {bool customer = false}) => AuditEntry(
  id: 'LOG-${i.toString().padLeft(4, '0')}',
  targetId: customer ? 'hidden-uid' : 'PROD-0012',
  actorId: 'auth-uid',
  actorEmail: 'shop@example.org',
  createdAt: DateTime(
    2025,
    8,
    4,
    23,
    59,
    59,
    999,
  ).subtract(Duration(days: 65 - i)),
  change: customer
      ? const AuditChange(
          AuditArea.customers,
          'Customer disabled',
          'Customer hidden-uid',
          'Account access disabled',
        )
      : const AuditChange(
          AuditArea.products,
          'Product edited',
          'Laundry Detergent · Fresh Linen',
          'Stock: Low stock → In stock · Prices: [45, 82, 155] → [55, 99, 175]',
        ),
);

AuditReport _report(String area, String search) => AuditReport(
  shopName: 'Sample Shop',
  area: area,
  search: search,
  names: const {'hidden-uid': (name: 'José Peña', createdAt: null)},
  entries: [for (var i = 65; i > 0; i--) _entry(i, customer: i.isEven)],
);

class _Repository extends Fake implements AdminRepository {
  int loads = 0;
  @override
  Stream<List<AuditEntry>> watchAuditLog({required int limit}) =>
      Stream.value([_entry(65)]);

  @override
  Future<AuditReport> loadAuditReport({
    required String area,
    required String search,
  }) async {
    loads++;
    return _report(area, search);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'All matches use display names and include the last millisecond of the day',
    () {
      final customers = _report('Customers', '  peÑA ');
      expect(customers.rows, hasLength(32));
      expect(customers.rows.first.subject, 'José Peña');
      expect(customers.rows.toString(), isNot(contains('uid')));
      expect(_report('Products', 'Peña').rows, isEmpty);
      final all = _report('All', '');
      final day = DateTime(2025, 8, 4);
      expect(all.during(day, day).single.log, 'LOG-0065');
      expect(all.during(null, null).last.log, 'LOG-0001');
    },
  );

  test('Generates a multi-page audit PDF from the full history', () async {
    final report = _report('All', '');
    final bytes = await ReportPdfService.buildAuditPdf(
      report: report,
      rows: report.rows,
      start: null,
      end: null,
      generatedAt: DateTime(2025, 8, 5, 12, 15),
    );
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
    expect(
      RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(bytes)).length,
      greaterThan(1),
    );
  });

  testWidgets(
    'Print and preview use the same filtered PDF without refetching',
    (tester) async {
      const channel = MethodChannel('net.nfet.printing');
      final messenger = tester.binding.defaultBinaryMessenger;
      final printJob = Completer<MethodCall>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'printingInfo') return {'canPrint': true};
        if (call.method == 'printPdf') {
          printJob.complete(call);
          return 1;
        }
        return null;
      });
      final repo = _Repository();
      await tester.pumpWidget(
        MaterialApp(
          theme: rondaTheme(),
          home: Scaffold(
            body: AuditLogScreen(repository: repo, onBack: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export PDF'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Print / Save PDF'));
      for (var i = 0; i < 100 && !printJob.isCompleted; i++) {
        // Asset reads use the engine's event loop while animations use the test clock.
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(printJob.isCompleted, isTrue);
      final args = (await printJob.future).arguments as Map;
      expect(args['name'], matches(r'^RefillRonda_audit_log_\d{8}\.pdf$'));
      Uint8List? printed;
      await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall('onLayout', args)),
        (data) => printed = channel.codec.decodeEnvelope(data!) as Uint8List,
      );
      await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(
          MethodCall('onCompleted', {'job': args['job'], 'completed': true}),
        ),
        null,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Preview PDF'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final preview = tester.widget<PdfPreview>(find.byType(PdfPreview));
      expect(preview.pdfFileName, args['name']);
      expect(
        await preview.build(PdfPageFormat.a4.landscape),
        orderedEquals(printed!),
      );
      expect(repo.loads, 1);
      await tester.pageBack();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Export uses the current search and category beyond the loaded page',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repo = _Repository();
      await tester.pumpWidget(
        MaterialApp(
          theme: rondaTheme(),
          home: Scaffold(
            body: AuditLogScreen(repository: repo, onBack: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Products  1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Products  1'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'shop@example.org');
      await tester.pumpAndSettle();
      expect(repo.loads, 0);
      await tester.tap(find.text('Export PDF'));
      await tester.pumpAndSettle();
      expect(find.text('33 changes in this PDF'), findsOneWidget);
      expect(find.textContaining('Current search'), findsOneWidget);
      expect(find.text('Preview PDF'), findsOneWidget);
      expect(find.text('Print / Save PDF'), findsOneWidget);
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(find.text('No matching changes'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Print / Save PDF'),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('All time'));
      await tester.pumpAndSettle();
      expect(repo.loads, 1);
      expect(find.text('33 changes in this PDF'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
