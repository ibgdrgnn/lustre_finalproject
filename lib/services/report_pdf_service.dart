import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' show BuildContext, MaterialPageRoute, Navigator, Scaffold, AppBar, Text;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/admin_access.dart';
import '../core/record_ids.dart';
import '../models/audit_report.dart';
import '../models/product_inventory.dart';
import '../models/refill_order.dart';
import '../models/bottle_record.dart';

// Brand colors according to RefillRonda guidelines
const pdfPrimaryTeal = PdfColor.fromInt(0xFF0B806F);
const pdfDarkForest = PdfColor.fromInt(0xFF172D27);
const pdfPaleMint = PdfColor.fromInt(0xFFEAF6F2);
const pdfInputBorder = PdfColor.fromInt(0xFFDCE8E2);
const pdfMutedGray = PdfColor.fromInt(0xFF82918A);
const pdfWhite = PdfColor.fromInt(0xFFFFFFFF);
const pdfLightRow = PdfColor.fromInt(0xFFF9FCFA);

enum ReportType {
  sales('Sales Report', 'Detailed financial transactions and revenue analysis'),
  inventory('Inventory Report', 'Product catalog, stock levels, and variety breakdown'),
  orders('Order Report', 'Customer orders, fulfillment methods, and status log'),
  customers('Customer Report', 'Registered customer profiles, activity, and spending'),
  refillActivity('Refill Activity Report', 'Reusable bottle borrowing, due dates, and return history');

  const ReportType(this.title, this.description);
  final String title;
  final String description;
}

class ReportPdfService {
  static String _formatDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final m = months[dt.month - 1];
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final amPm = dt.hour >= 12 ? 'PM' : 'AM';
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$m ${dt.day}, ${dt.year} $hour:$minute $amPm';
  }

  static String _formatShortDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  static String _currency(num val) => 'PHP ${val.toStringAsFixed(2)}';

  /// Loads the RefillRonda logo SVG string from assets.
  static Future<String?> loadLogoSvg() async {
    try {
      return await rootBundle.loadString('assets/refillronda_mark.svg');
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List> buildAuditPdf({
    required AuditReport report,
    required List<AuditRow> rows,
    required DateTime? start,
    required DateTime? end,
    required DateTime generatedAt,
  }) async {
    final logo = await loadLogoSvg();
    final regular = await rootBundle.load('assets/report_fonts/roboto-regular.ttf');
    final bold = await rootBundle.load('assets/report_fonts/roboto-bold.ttf');
    final pdf = pw.Document(
      title: 'RefillRonda Audit Log',
      theme: pw.ThemeData.withFont(base: pw.Font.ttf(regular), bold: pw.Font.ttf(bold)),
    );
    final period = start == null || end == null
        ? 'All Time'
        : _formatShortDate(start) == _formatShortDate(end)
        ? _formatShortDate(start)
        : '${_formatShortDate(start)} - ${_formatShortDate(end)}';
    final reportId = 'RR-AUD-${generatedAt.millisecondsSinceEpoch}';
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(28),
        maxPages: rows.length + 2,
        header: (context) => _buildPdfHeader(
          title: 'Admin Audit Log',
          reportId: reportId,
          period: period,
          generatedAt: _formatDate(generatedAt),
          shopName: report.shopName,
          logoSvg: logo,
        ),
        footer: _buildPdfFooter,
        build: (context) => [
          pw.SizedBox(height: 8),
          _buildSummaryCards([
            _kpiCard('TOTAL CHANGES', '${rows.length}'),
            _kpiCard('CATEGORY', report.area == 'All' ? 'All categories' : report.area),
            _kpiCard('SCOPE', report.searchApplied ? 'Search results' : 'All entries in period'),
          ]),
          pw.SizedBox(height: 12),
          pw.Table(
            border: pw.TableBorder.all(color: pdfInputBorder, width: 0.5),
            columnWidths: const {
              0: pw.FixedColumnWidth(71),
              1: pw.FixedColumnWidth(85),
              2: pw.FixedColumnWidth(104),
              3: pw.FlexColumnWidth(3),
              4: pw.FlexColumnWidth(4),
              5: pw.FixedColumnWidth(136),
            },
            children: [
              pw.TableRow(
                repeat: true,
                decoration: const pw.BoxDecoration(color: pdfPaleMint),
                children: [
                  for (final heading in ['Log ID', 'Date and time', 'Action', 'Subject', 'Change details', 'Admin'])
                    _cell(heading, isHeader: true),
                ],
              ),
              for (final (index, row) in rows.indexed)
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: index.isEven ? pdfWhite : pdfLightRow),
                  children: [
                    _cell([if (row.log.isNotEmpty) row.log, row.area].join('\n'), isBold: true),
                    _cell(_formatDate(row.time).replaceFirst('${row.time.year} ', '${row.time.year}\n')),
                    _cell(row.action, isBold: true),
                    _cell(row.subject),
                    _cell(row.detail.replaceAll(' → ', ' to ')),
                    _cell(row.admin),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
    return pdf.save();
  }

  /// Generates the PDF document for the chosen report type.
  static pw.Document buildReportDocument({
    required ReportType reportType,
    required DateTime? startDate,
    required DateTime? endDate,
    required String selectedShop,
    required Map<String, dynamic> shopData,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> orders,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> productsDocs,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> customersDocs,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> containersDocs,
    String? logoSvg,
  }) {
    final pdf = pw.Document();

    final now = DateTime.now();
    final generatedAt = _formatDate(now);
    final reportId = 'RR-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.millisecondsSinceEpoch.toString().substring(8)}';
    final shopName = shopData['name'] as String? ?? 'RefillRonda Station (Matina)';

    final periodStr = (startDate == null && endDate == null)
        ? 'All Time'
        : '${startDate != null ? _formatShortDate(startDate) : "Beginning"} - ${endDate != null ? _formatShortDate(endDate) : "Present"}';

    // Filter orders by date range
    final filteredOrders = orders.where((d) {
      final data = d.data();
      final ts = (data['createdAt'] as Timestamp?)?.toDate() ??
          (data['updatedAt'] as Timestamp?)?.toDate();
      if (ts == null) return true;
      if (startDate != null && ts.isBefore(startDate)) return false;
      if (endDate != null && ts.isAfter(endDate.add(const Duration(days: 1)))) return false;
      return true;
    }).toList();

    // Map customer IDs to names for quick lookup
    final customerMap = <String, Map<String, dynamic>>{
      for (final doc in customersDocs) doc.id: doc.data(),
    };

    switch (reportType) {
      case ReportType.sales:
        _buildSalesReport(
          pdf,
          reportId: reportId,
          generatedAt: generatedAt,
          periodStr: periodStr,
          shopName: shopName,
          orders: filteredOrders,
          customerMap: customerMap,
          logoSvg: logoSvg,
        );
        break;

      case ReportType.inventory:
        _buildInventoryReport(
          pdf,
          reportId: reportId,
          generatedAt: generatedAt,
          periodStr: periodStr,
          shopName: shopName,
          productsDocs: productsDocs,
          logoSvg: logoSvg,
        );
        break;

      case ReportType.orders:
        _buildOrdersReport(
          pdf,
          reportId: reportId,
          generatedAt: generatedAt,
          periodStr: periodStr,
          shopName: shopName,
          orders: filteredOrders,
          customerMap: customerMap,
          logoSvg: logoSvg,
        );
        break;

      case ReportType.customers:
        _buildCustomersReport(
          pdf,
          reportId: reportId,
          generatedAt: generatedAt,
          periodStr: periodStr,
          shopName: shopName,
          customersDocs: customersDocs,
          orders: orders,
          startDate: startDate,
          endDate: endDate,
          logoSvg: logoSvg,
        );
        break;

      case ReportType.refillActivity:
        _buildRefillActivityReport(
          pdf,
          reportId: reportId,
          generatedAt: generatedAt,
          periodStr: periodStr,
          shopName: shopName,
          containersDocs: containersDocs,
          customerMap: customerMap,
          startDate: startDate,
          endDate: endDate,
          logoSvg: logoSvg,
        );
        break;
    }

    return pdf;
  }

  // ────────────────────────── A. SALES REPORT ──────────────────────────

  static void _buildSalesReport(
    pw.Document pdf, {
    required String reportId,
    required String generatedAt,
    required String periodStr,
    required String shopName,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> orders,
    required Map<String, Map<String, dynamic>> customerMap,
    String? logoSvg,
  }) {
    final completedOrders = orders.where((d) => RefillOrder.isCompleted(d.data()['status'])).toList();
    final pendingOrders = orders.where((d) {
      final s = d.data()['status'] as String? ?? 'Placed';
      return !RefillOrder.isCompleted(s) && s != 'Cancelled';
    }).toList();
    final cancelledOrders = orders.where((d) => d.data()['status'] == 'Cancelled').toList();

    final totalCompletedSales = completedOrders.fold<double>(
      0,
      (totalSoFar, d) => totalSoFar + ((d.data()['subtotal'] as num?)?.toDouble() ?? 0),
    );
    final totalGrossSales = orders.fold<double>(
      0,
      (totalSoFar, d) => totalSoFar + ((d.data()['subtotal'] as num?)?.toDouble() ?? 0),
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(28),
        header: (context) => _buildPdfHeader(
          title: 'Sales & Revenue Report',
          reportId: reportId,
          period: periodStr,
          generatedAt: generatedAt,
          shopName: shopName,
          logoSvg: logoSvg,
        ),
        footer: (context) => _buildPdfFooter(context),
        build: (context) => [
          pw.SizedBox(height: 10),
          _buildSummaryCards([
            _kpiCard('COMPLETED SALES', _currency(totalCompletedSales)),
            _kpiCard('TOTAL BOOKED', _currency(totalGrossSales)),
            _kpiCard('COMPLETED ORDERS', '${completedOrders.length}'),
            _kpiCard('PENDING TRANSACTIONS', '${pendingOrders.length}'),
            _kpiCard('CANCELLED TRANSACTIONS', '${cancelledOrders.length}'),
          ]),
          pw.SizedBox(height: 14),
          pw.Text(
            'TRANSACTION DETAILS',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: pdfPrimaryTeal,
              letterSpacing: 1.0,
            ),
          ),
          pw.SizedBox(height: 6),
          if (orders.isEmpty)
            _buildEmptyNotice('No sales transactions recorded for this period.')
          else
            pw.Table(
              border: pw.TableBorder.all(color: pdfInputBorder, width: 0.5),
              columnWidths: {
                0: const pw.FixedColumnWidth(70),
                1: const pw.FixedColumnWidth(80),
                2: const pw.FlexColumnWidth(2),
                3: const pw.FlexColumnWidth(2),
                4: const pw.FixedColumnWidth(75),
                5: const pw.FixedColumnWidth(85),
                6: const pw.FixedColumnWidth(70),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: pdfPaleMint),
                  children: [
                    _cell('Order ID', isHeader: true),
                    _cell('Date', isHeader: true),
                    _cell('Customer', isHeader: true),
                    _cell('Items Ordered', isHeader: true),
                    _cell('Amount', isHeader: true, align: pw.TextAlign.right),
                    _cell('Payment Method', isHeader: true),
                    _cell('Status', isHeader: true),
                  ],
                ),
                ...orders.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final d = entry.value;
                  final m = d.data();
                  final shortId = RefillOrder.displayId(d.id);
                  final ts = (m['createdAt'] as Timestamp?)?.toDate() ??
                      (m['updatedAt'] as Timestamp?)?.toDate();
                  final dateStr = ts != null ? _formatShortDate(ts) : '—';
                  final custUid = d.reference.parent.parent?.id ?? '';
                  final cust = customerMap[custUid];
                  final custName = cust?['name'] as String? ??
                      cust?['displayName'] as String? ??
                      m['address'] as String? ??
                      'Customer';
                  final items = (m['items'] as List<dynamic>? ?? const [])
                      .whereType<Map>()
                      .map((e) => '${e['productName'] ?? 'Product'} (${e['size'] ?? ''})')
                      .join(', ');
                  final subtotal = (m['subtotal'] as num?)?.toDouble() ?? 0;
                  final payment = m['paymentMethod'] as String? ?? 'COD';
                  final status = m['status'] as String? ?? 'Placed';

                  return pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: idx.isEven ? pdfWhite : pdfLightRow,
                    ),
                    children: [
                      _cell(shortId, isBold: true),
                      _cell(dateStr),
                      _cell(custName),
                      _cell(items.isNotEmpty ? items : 'Refill order'),
                      _cell(_currency(subtotal), align: pw.TextAlign.right, isBold: true),
                      _cell(payment),
                      _cell(status),
                    ],
                  );
                }),
              ],
            ),
          pw.SizedBox(height: 18),
          _buildSignatures(),
        ],
      ),
    );
  }

  // ────────────────────────── B. INVENTORY REPORT ──────────────────────

  static void _buildInventoryReport(
    pw.Document pdf, {
    required String reportId,
    required String generatedAt,
    required String periodStr,
    required String shopName,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> productsDocs,
    String? logoSvg,
  }) {
    final productList = ProductInventory.fromRecords({
      for (final d in productsDocs) d.id: d.data(),
    }).active.map((item) => item.product).toList();
    final totalProducts = productList.length;
    final available = productList.where((p) => p.stock.toLowerCase().contains('available') || p.stock.toLowerCase().contains('in stock')).length;
    final lowStock = productList.where((p) => p.stock.toLowerCase().contains('low')).length;
    final outOfStock = productList.where((p) => p.stock.toLowerCase().contains('out')).length;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(28),
        header: (context) => _buildPdfHeader(
          title: 'Inventory & Stock Report',
          reportId: reportId,
          period: periodStr,
          generatedAt: generatedAt,
          shopName: shopName,
          logoSvg: logoSvg,
        ),
        footer: (context) => _buildPdfFooter(context),
        build: (context) => [
          pw.SizedBox(height: 10),
          _buildSummaryCards([
            _kpiCard('TOTAL PRODUCTS / VARIANTS', '$totalProducts'),
            _kpiCard('AVAILABLE TODAY', '$available'),
            _kpiCard('LOW STOCK', '$lowStock'),
            _kpiCard('OUT OF STOCK', '$outOfStock'),
          ]),
          pw.SizedBox(height: 14),
          pw.Text(
            'INVENTORY CATALOG & VARIANT DETAILS',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: pdfPrimaryTeal,
              letterSpacing: 1.0,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Table(
            border: pw.TableBorder.all(color: pdfInputBorder, width: 0.5),
            columnWidths: {
              0: const pw.FixedColumnWidth(80),
              1: const pw.FlexColumnWidth(3),
              2: const pw.FlexColumnWidth(2),
              3: const pw.FlexColumnWidth(2),
              4: const pw.FlexColumnWidth(3),
              5: const pw.FixedColumnWidth(85),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: pdfPaleMint),
                children: [
                  _cell('Product ID', isHeader: true),
                  _cell('Product Name', isHeader: true),
                  _cell('Scent / Variety', isHeader: true),
                  _cell('Category', isHeader: true),
                  _cell('Prices (500mL / 1L / 2L)', isHeader: true),
                  _cell('Stock Status', isHeader: true),
                ],
              ),
              ...productList.asMap().entries.map((entry) {
                final idx = entry.key;
                final p = entry.value;
                final priceText = p.prices.length >= 3
                    ? '${_currency(p.prices[0])} / ${_currency(p.prices[1])} / ${_currency(p.prices[2])}'
                    : p.prices.map((pr) => _currency(pr)).join(' / ');

                return pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: idx.isEven ? pdfWhite : pdfLightRow,
                  ),
                  children: [
                    _cell(p.id, isBold: true),
                    _cell(p.name),
                    _cell(p.scent),
                    _cell(p.category),
                    _cell(priceText),
                    _cell(p.stock, isBold: p.stock.toLowerCase().contains('low') || p.stock.toLowerCase().contains('out')),
                  ],
                );
              }),
            ],
          ),
          pw.SizedBox(height: 18),
          _buildSignatures(),
        ],
      ),
    );
  }

  // ────────────────────────── C. ORDER REPORT ──────────────────────────

  static void _buildOrdersReport(
    pw.Document pdf, {
    required String reportId,
    required String generatedAt,
    required String periodStr,
    required String shopName,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> orders,
    required Map<String, Map<String, dynamic>> customerMap,
    String? logoSvg,
  }) {
    final completed = orders.where((d) => RefillOrder.isCompleted(d.data()['status'])).length;
    final pending = orders.where((d) {
      final s = d.data()['status'] as String? ?? 'Placed';
      return !RefillOrder.isCompleted(s) && s != 'Cancelled';
    }).length;
    final cancelled = orders.where((d) => d.data()['status'] == 'Cancelled').length;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(28),
        header: (context) => _buildPdfHeader(
          title: 'Order Fulfillment Report',
          reportId: reportId,
          period: periodStr,
          generatedAt: generatedAt,
          shopName: shopName,
          logoSvg: logoSvg,
        ),
        footer: (context) => _buildPdfFooter(context),
        build: (context) => [
          pw.SizedBox(height: 10),
          _buildSummaryCards([
            _kpiCard('TOTAL ORDERS', '${orders.length}'),
            _kpiCard('COMPLETED ORDERS', '$completed'),
            _kpiCard('IN-PROGRESS / PENDING', '$pending'),
            _kpiCard('CANCELLED', '$cancelled'),
          ]),
          pw.SizedBox(height: 14),
          pw.Text(
            'ORDERS & FULFILLMENT LOG',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: pdfPrimaryTeal,
              letterSpacing: 1.0,
            ),
          ),
          pw.SizedBox(height: 6),
          if (orders.isEmpty)
            _buildEmptyNotice('No orders found for this period.')
          else
            pw.Table(
              border: pw.TableBorder.all(color: pdfInputBorder, width: 0.5),
              columnWidths: {
                0: const pw.FixedColumnWidth(75),
                1: const pw.FlexColumnWidth(2),
                2: const pw.FixedColumnWidth(80),
                3: const pw.FixedColumnWidth(90),
                4: const pw.FlexColumnWidth(2),
                5: const pw.FixedColumnWidth(75),
                6: const pw.FixedColumnWidth(75),
                7: const pw.FixedColumnWidth(75),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: pdfPaleMint),
                  children: [
                    _cell('Order ID', isHeader: true),
                    _cell('Customer Name', isHeader: true),
                    _cell('Order Date', isHeader: true),
                    _cell('Fulfillment', isHeader: true),
                    _cell('Delivery Address', isHeader: true),
                    _cell('Amount', isHeader: true, align: pw.TextAlign.right),
                    _cell('Payment', isHeader: true),
                    _cell('Order Status', isHeader: true),
                  ],
                ),
                ...orders.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final d = entry.value;
                  final m = d.data();
                  final shortId = RefillOrder.displayId(d.id);
                  final custUid = d.reference.parent.parent?.id ?? '';
                  final cust = customerMap[custUid];
                  final custName = cust?['name'] as String? ??
                      cust?['displayName'] as String? ??
                      'Customer';
                  final ts = (m['createdAt'] as Timestamp?)?.toDate() ??
                      (m['updatedAt'] as Timestamp?)?.toDate();
                  final dateStr = ts != null ? _formatShortDate(ts) : '—';
                  final method = m['fulfillmentMethod'] as String? ?? 'Pickup';
                  final address = m['address'] as String? ?? 'Pickup Hub';
                  final subtotal = (m['subtotal'] as num?)?.toDouble() ?? 0;
                  final payment = m['paymentMethod'] as String? ?? 'COD';
                  final status = m['status'] as String? ?? 'Placed';

                  return pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: idx.isEven ? pdfWhite : pdfLightRow,
                    ),
                    children: [
                      _cell(shortId, isBold: true),
                      _cell(custName),
                      _cell(dateStr),
                      _cell(method),
                      _cell(address),
                      _cell(_currency(subtotal), align: pw.TextAlign.right, isBold: true),
                      _cell(payment),
                      _cell(status),
                    ],
                  );
                }),
              ],
            ),
          pw.SizedBox(height: 18),
          _buildSignatures(),
        ],
      ),
    );
  }

  // ────────────────────────── D. CUSTOMER REPORT ────────────────────────

  static void _buildCustomersReport(
    pw.Document pdf, {
    required String reportId,
    required String generatedAt,
    required String periodStr,
    required String shopName,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> customersDocs,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> orders,
    required DateTime? startDate,
    required DateTime? endDate,
    String? logoSvg,
  }) {
    // Filter non-admin customers
    final validCustomers = customersDocs.where((doc) {
      final data = doc.data();
      final email = (data['email'] ?? data['emailAddress'] ?? '').toString().trim().toLowerCase();
      return doc.id != adminUid && email != adminEmail;
    }).toList();

    final activeCount = validCustomers.where((d) => (d.data()['isActive'] as bool?) != false).length;
    final inactiveCount = validCustomers.length - activeCount;

    // Aggregate orders & purchases per customer
    final orderCountByCustomer = <String, int>{};
    final spendByCustomer = <String, double>{};
    for (final order in orders) {
      final uid = order.reference.parent.parent?.id;
      if (uid != null) {
        orderCountByCustomer[uid] = (orderCountByCustomer[uid] ?? 0) + 1;
        final subtotal = (order.data()['subtotal'] as num?)?.toDouble() ?? 0;
        spendByCustomer[uid] = (spendByCustomer[uid] ?? 0) + subtotal;
      }
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(28),
        header: (context) => _buildPdfHeader(
          title: 'Customer Directory & Accounts Report',
          reportId: reportId,
          period: periodStr,
          generatedAt: generatedAt,
          shopName: shopName,
          logoSvg: logoSvg,
        ),
        footer: (context) => _buildPdfFooter(context),
        build: (context) => [
          pw.SizedBox(height: 10),
          _buildSummaryCards([
            _kpiCard('REGISTERED CUSTOMERS', '${validCustomers.length}'),
            _kpiCard('ACTIVE ACCOUNTS', '$activeCount'),
            _kpiCard('DISABLED / INACTIVE', '$inactiveCount'),
          ]),
          pw.SizedBox(height: 14),
          pw.Text(
            'CUSTOMER ACCOUNT DIRECTORY',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: pdfPrimaryTeal,
              letterSpacing: 1.0,
            ),
          ),
          pw.SizedBox(height: 6),
          if (validCustomers.isEmpty)
            _buildEmptyNotice('No registered customer accounts found.')
          else
            pw.Table(
              border: pw.TableBorder.all(color: pdfInputBorder, width: 0.5),
              columnWidths: {
                0: const pw.FixedColumnWidth(80),
                1: const pw.FlexColumnWidth(2),
                2: const pw.FlexColumnWidth(3),
                3: const pw.FixedColumnWidth(90),
                4: const pw.FixedColumnWidth(80),
                5: const pw.FixedColumnWidth(60),
                6: const pw.FixedColumnWidth(80),
                7: const pw.FixedColumnWidth(70),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: pdfPaleMint),
                  children: [
                    _cell('Customer code', isHeader: true),
                    _cell('Customer Name', isHeader: true),
                    _cell('Email Address', isHeader: true),
                    _cell('Phone Number', isHeader: true),
                    _cell('Joined Date', isHeader: true),
                    _cell('Orders', isHeader: true, align: pw.TextAlign.right),
                    _cell('Total Spent', isHeader: true, align: pw.TextAlign.right),
                    _cell('Status', isHeader: true),
                  ],
                ),
                ...validCustomers.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final d = entry.value;
                  final m = d.data();
                  final customerCode = RecordIds.profileCode(m);
                  final name = m['name'] as String? ?? m['displayName'] as String? ?? 'Customer';
                  final email = m['email'] as String? ?? m['emailAddress'] as String? ?? '—';
                  final phone = m['phoneNumber'] as String? ?? '—';
                  final ts = (m['createdAt'] as Timestamp?)?.toDate();
                  final joinedStr = ts != null ? _formatShortDate(ts) : '—';
                  final numOrders = orderCountByCustomer[d.id] ?? 0;
                  final totalSpend = spendByCustomer[d.id] ?? 0;
                  final isActive = m['isActive'] as bool? ?? true;

                  return pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: idx.isEven ? pdfWhite : pdfLightRow,
                    ),
                    children: [
                      _cell(customerCode, isBold: true),
                      _cell(name),
                      _cell(email),
                      _cell(phone),
                      _cell(joinedStr),
                      _cell('$numOrders', align: pw.TextAlign.right),
                      _cell(_currency(totalSpend), align: pw.TextAlign.right, isBold: true),
                      _cell(isActive ? 'Active' : 'Disabled'),
                    ],
                  );
                }),
              ],
            ),
          pw.SizedBox(height: 18),
          _buildSignatures(),
        ],
      ),
    );
  }

  // ────────────────────────── E. REFILL ACTIVITY REPORT ────────────────

  static void _buildRefillActivityReport(
    pw.Document pdf, {
    required String reportId,
    required String generatedAt,
    required String periodStr,
    required String shopName,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> containersDocs,
    required Map<String, Map<String, dynamic>> customerMap,
    required DateTime? startDate,
    required DateTime? endDate,
    String? logoSvg,
  }) {
    final filteredContainers = containersDocs.where((d) {
      final data = d.data();
      final ts = (data['createdAt'] as Timestamp?)?.toDate() ??
          (data['returnedAt'] as Timestamp?)?.toDate();
      if (ts == null) return true;
      if (startDate != null && ts.isBefore(startDate)) return false;
      if (endDate != null && ts.isAfter(endDate.add(const Duration(days: 1)))) return false;
      return true;
    }).toList();

    final totalContainers = filteredContainers.length;
    final returnedCount = filteredContainers.where((d) => d.data()['status'] == 'Returned').length;
    final borrowedCount = totalContainers - returnedCount;
    final returnRate = totalContainers > 0
        ? (returnedCount / totalContainers * 100).toStringAsFixed(1)
        : '0.0';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(28),
        header: (context) => _buildPdfHeader(
          title: 'Refill Activity & Container Returns Report',
          reportId: reportId,
          period: periodStr,
          generatedAt: generatedAt,
          shopName: shopName,
          logoSvg: logoSvg,
        ),
        footer: (context) => _buildPdfFooter(context),
        build: (context) => [
          pw.SizedBox(height: 10),
          _buildSummaryCards([
            _kpiCard('TOTAL REFILL TRANSACTIONS', '$totalContainers'),
            _kpiCard('RETURNED CONTAINERS', '$returnedCount'),
            _kpiCard('BORROWED OUT', '$borrowedCount'),
            _kpiCard('RETURN RATE', '$returnRate%'),
          ]),
          pw.SizedBox(height: 14),
          pw.Text(
            'REUSABLE BOTTLE TRANSACTION LOG',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: pdfPrimaryTeal,
              letterSpacing: 1.0,
            ),
          ),
          pw.SizedBox(height: 6),
          if (filteredContainers.isEmpty)
            _buildEmptyNotice('No container refill activity recorded for this period.')
          else
            pw.Table(
              border: pw.TableBorder.all(color: pdfInputBorder, width: 0.5),
              columnWidths: {
                0: const pw.FixedColumnWidth(80),
                1: const pw.FixedColumnWidth(80),
                2: const pw.FlexColumnWidth(2),
                3: const pw.FlexColumnWidth(3),
                4: const pw.FixedColumnWidth(60),
                5: const pw.FixedColumnWidth(80),
                6: const pw.FixedColumnWidth(75),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: pdfPaleMint),
                  children: [
                    _cell('Record ID', isHeader: true),
                    _cell('Order ID', isHeader: true),
                    _cell('Customer', isHeader: true),
                    _cell('Product Name', isHeader: true),
                    _cell('Bottle Size', isHeader: true),
                    _cell('Return Due', isHeader: true),
                    _cell('Status', isHeader: true),
                  ],
                ),
                ...filteredContainers.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final d = entry.value;
                  final m = d.data();
                  final shortId = BottleRecord.manualCode(d.id);
                  final orderId = m['orderId'] is String ? RefillOrder.displayId(m['orderId']) : '—';
                  final custUid = d.reference.parent.parent?.id ?? '';
                  final cust = customerMap[custUid];
                  final custName = cust?['name'] as String? ??
                      cust?['displayName'] as String? ??
                      'Customer';
                  final product = m['productName'] as String? ?? 'Reusable Bottle';
                  final size = m['size'] as String? ?? '1 L';
                  final returnDue = m['returnDue'] as String? ?? '—';
                  final status = m['status'] as String? ?? 'Borrowed';

                  return pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: idx.isEven ? pdfWhite : pdfLightRow,
                    ),
                    children: [
                      _cell(shortId, isBold: true),
                      _cell(orderId),
                      _cell(custName),
                      _cell(product),
                      _cell(size),
                      _cell(returnDue),
                      _cell(status, isBold: status == 'Returned'),
                    ],
                  );
                }),
              ],
            ),
          pw.SizedBox(height: 18),
          _buildSignatures(),
        ],
      ),
    );
  }

  // ────────────────────────── SHARED WIDGETS ──────────────────────────

  static pw.Widget _buildPdfHeader({
    required String title,
    required String reportId,
    required String period,
    required String generatedAt,
    required String shopName,
    String? logoSvg,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    if (logoSvg != null && logoSvg.isNotEmpty)
                      pw.Container(
                        width: 26,
                        height: 26,
                        child: pw.SvgImage(
                          svg: logoSvg,
                          fit: pw.BoxFit.contain,
                        ),
                      )
                    else
                      pw.Container(
                        width: 14,
                        height: 14,
                        decoration: const pw.BoxDecoration(
                          color: pdfPrimaryTeal,
                          shape: pw.BoxShape.circle,
                        ),
                      ),
                    pw.SizedBox(width: 8),
                    pw.Text(
                      'RefillRonda',
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: pdfPrimaryTeal,
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  title,
                  style: pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    color: pdfDarkForest,
                  ),
                ),
                pw.Text(
                  'Shop: $shopName',
                  style: const pw.TextStyle(fontSize: 9, color: pdfMutedGray),
                ),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: pw.BoxDecoration(
                    color: pdfPaleMint,
                    borderRadius: pw.BorderRadius.circular(4),
                    border: pw.Border.all(color: pdfPrimaryTeal, width: 0.5),
                  ),
                  child: pw.Text(
                    'OFFICIAL REPORT',
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                      color: pdfPrimaryTeal,
                    ),
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Report ID: $reportId',
                  style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Period: $period',
                  style: const pw.TextStyle(fontSize: 8.5, color: pdfDarkForest),
                ),
                pw.Text(
                  'Generated: $generatedAt',
                  style: const pw.TextStyle(fontSize: 8, color: pdfMutedGray),
                ),
                pw.Text(
                  'Prepared by: Admin ($adminEmail)',
                  style: const pw.TextStyle(fontSize: 8, color: pdfMutedGray),
                ),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Divider(color: pdfPrimaryTeal, thickness: 1.5, height: 10),
      ],
    );
  }

  static pw.Widget _buildPdfFooter(pw.Context context) {
    return pw.Column(
      children: [
        pw.Divider(color: pdfInputBorder, thickness: 0.5, height: 8),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'RefillRonda Administrative & Environmental Service System',
              style: const pw.TextStyle(fontSize: 7.5, color: pdfMutedGray),
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 7.5, color: pdfMutedGray),
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildSummaryCards(List<pw.Widget> cards) {
    return pw.Row(
      children: [
        for (int i = 0; i < cards.length; i++) ...[
          if (i > 0) pw.SizedBox(width: 8),
          cards[i],
        ],
      ],
    );
  }

  static pw.Widget _kpiCard(String label, String value) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: pw.BoxDecoration(
          color: pdfPaleMint,
          borderRadius: pw.BorderRadius.circular(6),
          border: pw.Border.all(color: pdfPrimaryTeal, width: 0.8),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: const pw.TextStyle(fontSize: 7, color: pdfMutedGray),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: pdfPrimaryTeal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _cell(
    String text, {
    bool isHeader = false,
    bool isBold = false,
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 5),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 8,
          fontWeight: (isHeader || isBold) ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: isHeader ? pdfPrimaryTeal : pdfDarkForest,
        ),
      ),
    );
  }

  static pw.Widget _buildEmptyNotice(String text) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(20),
      alignment: pw.Alignment.center,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: pdfInputBorder, width: 0.5),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(
        text,
        style: const pw.TextStyle(color: pdfMutedGray, fontSize: 10),
      ),
    );
  }

  static pw.Widget _buildSignatures() {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Prepared by: Administrator ($adminEmail)',
              style: const pw.TextStyle(fontSize: 8, color: pdfDarkForest),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              'Status: Certified Official Report',
              style: const pw.TextStyle(fontSize: 7.5, color: pdfMutedGray),
            ),
          ],
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text(
              'Reviewed by: ____________________________________',
              style: const pw.TextStyle(fontSize: 8, color: pdfDarkForest),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              'Signature / Date',
              style: const pw.TextStyle(fontSize: 7.5, color: pdfMutedGray),
            ),
          ],
        ),
      ],
    );
  }

  /// Opens the PDF print / download dialog directly.
  static Future<void> printReport({
    required ReportType reportType,
    required DateTime? startDate,
    required DateTime? endDate,
    required String selectedShop,
    required Map<String, dynamic> shopData,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> orders,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> productsDocs,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> customersDocs,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> containersDocs,
  }) async {
    final logoSvg = await loadLogoSvg();

    final pdf = buildReportDocument(
      reportType: reportType,
      startDate: startDate,
      endDate: endDate,
      selectedShop: selectedShop,
      shopData: shopData,
      orders: orders,
      productsDocs: productsDocs,
      customersDocs: customersDocs,
      containersDocs: containersDocs,
      logoSvg: logoSvg,
    );

    final slug = reportType.name;
    final dateStr = '${DateTime.now().year}${DateTime.now().month.toString().padLeft(2, '0')}${DateTime.now().day.toString().padLeft(2, '0')}';

    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name: 'RefillRonda_${slug}_$dateStr.pdf',
    );
  }

  /// Opens a full screen PDF preview dialog so administrator can review, zoom, and print.
  static void previewReport({
    required BuildContext context,
    required ReportType reportType,
    required DateTime? startDate,
    required DateTime? endDate,
    required String selectedShop,
    required Map<String, dynamic> shopData,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> orders,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> productsDocs,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> customersDocs,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> containersDocs,
  }) {
    final slug = reportType.name;
    final dateStr = '${DateTime.now().year}${DateTime.now().month.toString().padLeft(2, '0')}${DateTime.now().day.toString().padLeft(2, '0')}';

    previewPdf(
      context: context,
      title: reportType.title,
      fileName: 'RefillRonda_${slug}_$dateStr.pdf',
      build: (format) async {
        final logoSvg = await loadLogoSvg();
        final pdf = buildReportDocument(
          reportType: reportType,
          startDate: startDate,
          endDate: endDate,
          selectedShop: selectedShop,
          shopData: shopData,
          orders: orders,
          productsDocs: productsDocs,
          customersDocs: customersDocs,
          containersDocs: containersDocs,
          logoSvg: logoSvg,
        );
        return pdf.save();
      },
    );
  }

  static Future<void> previewPdf({
    required BuildContext context,
    required String title,
    required String fileName,
    required LayoutCallback build,
    PdfPageFormat? format,
  }) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: Text('$title Preview')),
          body: PdfPreview(
            build: build,
            initialPageFormat: format,
            canChangeOrientation: false,
            canChangePageFormat: false,
            canDebug: false,
            pdfFileName: fileName,
          ),
        ),
      ),
    );
  }
}
