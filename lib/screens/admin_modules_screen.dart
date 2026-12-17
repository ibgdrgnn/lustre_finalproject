import 'dart:typed_data';
import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/validation.dart';
import '../core/record_ids.dart';
import '../core/app_colors.dart';
import '../core/admin_access.dart';
import '../core/formatters.dart' show peso;
import '../models/bottle_record.dart';
import '../models/product_inventory.dart';
import '../models/refill_order.dart';
import '../widgets/admin_order_status.dart';
import '../services/admin_repository.dart';
import '../services/customer_repository.dart' show customerEnabled;
import '../services/cloudinary_service.dart';
import '../services/gcash_proof_service.dart';
import '../services/report_pdf_service.dart';
import '../widgets/admin_ui.dart';
import '../widgets/ronda_ui.dart';
import '../widgets/common_widgets.dart';
import '../widgets/gcash_proof.dart';
import 'audit_log_screen.dart';
import 'product_archives_screen.dart';
import 'bottle_qr_scanner_screen.dart';
import 'order_details_screen.dart';

class AdminModuleScreen extends StatelessWidget {
  const AdminModuleScreen({
    super.key,
    required this.section,
    required this.repository,
    required this.onNavigate,
  });
  final int section;
  final AdminRepository repository;
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) => switch (section) {
    0 => _Overview(repository: repository, onNavigate: onNavigate),
    1 => _Orders(repository: repository),
    2 => _Products(repository: repository),
    3 => _More(onNavigate: onNavigate, repository: repository),
    4 => _Shop(repository: repository, onBack: () => onNavigate(3)),
    5 => _Customers(repository: repository, onBack: () => onNavigate(3)),
    6 => _Orders(
      repository: repository,
      deliveriesOnly: true,
      onBack: () => onNavigate(3),
    ),
    7 => _Containers(repository: repository, onBack: () => onNavigate(3)),
    8 => _Reports(repository: repository, onBack: () => onNavigate(3)),
    9 => AuditLogScreen(repository: repository, onBack: () => onNavigate(3)),
    _ => _More(onNavigate: onNavigate, repository: repository),
  };
}

Widget _error(Object error) => Center(
  child: Padding(
    padding: const EdgeInsets.all(24),
    child: Text(
      error.toString().contains('permission-denied')
          ? 'You do not have access to these records. Contact the shop owner.'
          : 'Could not load data. Check your connection and try again.',
      textAlign: TextAlign.center,
    ),
  ),
);
Widget _empty(String text) => Center(
  child: Text(text, style: const TextStyle(color: rrMuted)),
);

// ───────────────────────────── Overview ──────────────────────────────

class _Overview extends StatefulWidget {
  const _Overview({required this.repository, required this.onNavigate});
  final AdminRepository repository;
  final ValueChanged<int> onNavigate;

  @override
  State<_Overview> createState() => _OverviewState();
}

typedef _ShopDoc = QueryDocumentSnapshot<Map<String, dynamic>>;

bool needsRestock(Map<String, dynamic> data) {
  final status = (data['stockLabel'] ?? data['stock'] ?? '')
      .toString()
      .toLowerCase();
  return data['isActive'] != false &&
      (status.contains('low') || status.contains('out'));
}

DateTime? _orderDate(_ShopDoc doc) {
  final value = doc.data()['createdAt'] ?? doc.data()['updatedAt'];
  return value is Timestamp
      ? value.toDate()
      : value is DateTime
      ? value
      : null;
}

int _newestFirst(_ShopDoc a, _ShopDoc b) =>
    (_orderDate(b)?.millisecondsSinceEpoch ?? 0).compareTo(
      _orderDate(a)?.millisecondsSinceEpoch ?? 0,
    );

class _OverviewState extends State<_Overview> {
  String _period = 'All Time';
  late final _orders = widget.repository.watchOrders();
  late final _containers = widget.repository.watchContainers();
  late final _products = widget.repository.watchProducts();

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _orders,
    builder: (context, orderSnap) => StreamBuilder(
      stream: _containers,
      builder: (context, containerSnap) => StreamBuilder(
        stream: _products,
        builder: (context, productSnap) {
          final error =
              orderSnap.error ?? containerSnap.error ?? productSnap.error;
          if (error != null) return _error(error);
          if (!orderSnap.hasData ||
              !containerSnap.hasData ||
              !productSnap.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: rrGreen),
            );
          }
          final orders = [...orderSnap.data!]..sort(_newestFirst);
          final now = DateTime.now();
          final today = DateUtils.dateOnly(now);
          final start = switch (_period) {
            'Today' => today,
            'This Week' => DateTime(
              now.year,
              now.month,
              now.day - now.weekday + 1,
            ),
            'This Month' => DateTime(now.year, now.month),
            _ => null,
          };
          final week = List<double>.filled(7, 0);
          int paid = 0, pending = 0, total = 0;
          double sales = 0;
          for (final doc in orders) {
            final data = doc.data();
            final date = _orderDate(doc);
            final inPeriod =
                start == null ||
                (date != null && !date.isBefore(start) && !date.isAfter(now));
            if (inPeriod) total++;
            final status = (data['status'] ?? 'Placed').toString().trim();
            if (status == 'Cancelled') continue;
            final completed = RefillOrder.isCompleted(status);
            if (!completed) pending++;
            if (!completed &&
                data['paymentStatus']?.toString().toLowerCase() != 'paid')
              continue;
            final amount = (data['subtotal'] as num?)?.toDouble() ?? 0;
            if (inPeriod) {
              paid++;
              sales += amount;
            }
            if (date == null) continue;
            final index =
                6 -
                DateTime.utc(today.year, today.month, today.day)
                    .difference(DateTime.utc(date.year, date.month, date.day))
                    .inDays;
            if (index >= 0 && index < 7) week[index] += amount;
          }
          final borrowed = containerSnap.data!.where(
            (doc) => doc.data()['status'] != 'Returned',
          );
          final overdue = borrowed.where((doc) {
            final value = doc.data()['returnDue'] ?? doc.data()['dueDate'];
            final due = value is Timestamp
                ? value.toDate()
                : DateTime.tryParse(value.toString());
            return due != null && due.isBefore(today);
          }).length;
          final low = productSnap.data!
              .where((doc) => needsRestock(doc.data()))
              .length;
          final nav = widget.onNavigate;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
            children: [
              ShopHeading(
                'Shop overview',
                eyebrow:
                    'Admin   ·   ${MaterialLocalizations.of(context).formatMediumDate(now)}',
              ),
              ShopSales(
                sales: sales,
                paidCount: paid,
                period: _period,
                week: week,
                today: today,
                onPeriod: (value) => setState(() => _period = value),
                onReports: () => nav(8),
              ),
              const SizedBox(height: 14),
              ShopCounts([
                (Icons.receipt_long_outlined, 'Orders', total, () => nav(1)),
                (
                  Icons.shopping_bag_outlined,
                  'Open orders',
                  pending,
                  () => nav(1),
                ),
                (
                  Icons.recycling_rounded,
                  'On loan',
                  borrowed.length,
                  () => nav(7),
                ),
              ], entryColors: const {'Open orders': rrAlertBlue, 'On loan': rrAlertBlue}),
              if (low > 0)
                ShopAlert(
                  '$low ${low == 1 ? 'item' : 'items'} low or out of stock!',
                  Icons.error_rounded,
                  () => nav(2),
                  tone: AlertTone.danger,
                ),
              if (overdue > 0)
                ShopAlert(
                  '$overdue overdue ${overdue == 1 ? 'bottle' : 'bottles'}',
                  Icons.schedule_rounded,
                  () => nav(7),
                  tone: AlertTone.warning,
                ),
              if (pending > 0)
                ShopAlert(
                  '$pending ${pending == 1 ? 'order needs' : 'orders need'} fulfillment',
                  Icons.shopping_bag_outlined,
                  () => nav(1),
                ),
              const SizedBox(height: 20),
              RondaSectionTitle(
                'Recent orders',
                action: 'View all',
                onTap: () => nav(1),
              ),
              const SizedBox(height: 8),
              if (orders.isEmpty) _empty('New orders will appear here.'),
              for (final doc in orders.take(4)) _recentOrder(doc),
              const SizedBox(height: 20),
              RondaSectionTitle(
                'Quick actions',
                action: 'All tools',
                onTap: () => nav(3),
              ),
              const SizedBox(height: 8),
              for (final pair in const [
                [
                  (2, Icons.add_box_outlined, 'Products', Color(0xFF68458B)),
                  (7, Icons.qr_code_scanner_rounded, 'Scan return', rrDeepGreen),
                ],
                [
                  (1, Icons.receipt_long_outlined, 'Orders', rrAlertBlue),
                  (8, Icons.print_outlined, 'Reports', rrAlertAmber),
                ],
              ]) ...[
                Row(
                  children: [
                    for (final entry in pair) ...[
                      if (entry != pair.first) const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            foregroundColor: entry.$4,
                            backgroundColor: Color.alphaBlend(
                              entry.$4.withValues(alpha: 0.06),
                              Colors.white,
                            ),
                            side: BorderSide(
                              color: entry.$4.withValues(alpha: 0.28),
                            ),
                          ),
                          onPressed: () => nav(entry.$1),
                          icon: Icon(entry.$2, size: 18),
                          label: Text(
                            entry.$3,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ],
          );
        },
      ),
    ),
  );

  Widget _recentOrder(_ShopDoc doc) {
    final order = RefillOrder.fromSnapshot(doc);
    final data = doc.data();
    final delivery = order.method.toLowerCase().contains('deliver');
    final items = order.lines.map((line) => line.product.name).join(', ');
    final name = data['customerName'] ?? data['userName'];
    return Card(
      clipBehavior: Clip.antiAlias,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 9),
      child: InkWell(
        onTap: () => openOrderDetails(context, order, admin: true),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: rrMint,
                child: Icon(
                  delivery
                      ? Icons.local_shipping_outlined
                      : Icons.storefront_rounded,
                  size: 20,
                  color: rrDeepGreen,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            order.id,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        Expanded(
                          child: FittedBox(
                            alignment: Alignment.centerRight,
                            fit: BoxFit.scaleDown,
                            child: Text(
                              peso(order.total),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: rrDeepGreen,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [?name, items.isEmpty ? order.method : items].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: rrMuted, fontSize: 12),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          order.status,
                          style: TextStyle(
                            color: AlertTone.forOrder(order.status).ink,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          order.paymentStatus.isEmpty
                              ? 'Unpaid'
                              : order.paymentStatus,
                          style: TextStyle(
                            color:
                                order.paymentStatus.toLowerCase() ==
                                    'pending review'
                                ? AlertTone.warning.ink
                                : rrMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, size: 18, color: rrMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _More extends StatelessWidget {
  const _More({required this.onNavigate, required this.repository});
  final AdminRepository repository;
  final ValueChanged<int> onNavigate;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 26),
    children: [
      const ShopHeading('Shop tools'),
      for (final group in const [
        (
          'Operations',
          [
            (
              7,
              'Reusable containers',
              'Scan returns and track bottles on loan',
              Icons.qr_code_scanner_rounded,
              rrDeepGreen,
            ),
            (
              6,
              'Deliveries',
              'Review addresses and update orders',
              Icons.local_shipping_outlined,
              rrAlertBlue,
            ),
            (
              10,
              'Archives',
              'View and restore archived products',
              Icons.archive_outlined,
              rrAlertAmber,
            ),
            (
              5,
              'Customers',
              'Find profiles and manage access',
              Icons.people_alt_outlined,
              Color(0xFF68458B),
            ),
          ],
        ),
        (
          'Business',
          [
            (
              8,
              'Reports & analytics',
              'Explore sales and export reports',
              Icons.bar_chart_rounded,
              rrAlertAmber,
            ),
            (
              9,
              'Audit log',
              'Review changes made by admins',
              Icons.history_rounded,
              Color(0xFF32677D),
            ),
            (
              4,
              'Shop settings',
              'Store hours, contact details and fees',
              Icons.storefront_rounded,
              Color(0xFF526781),
            ),
          ],
        ),
      ]) ...[
        const SizedBox(height: 8),
        RondaSectionTitle(group.$1),
        const SizedBox(height: 10),
        Card(
          clipBehavior: Clip.antiAlias,
          margin: EdgeInsets.zero,
          color: Colors.white,
          child: Column(
            children: [
              for (final entry in group.$2) ...[
                if (entry != group.$2.first)
                  const Divider(indent: 72, height: 1),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: Color.alphaBlend(entry.$5.withValues(alpha: 0.11), Colors.white),
                    child: Icon(entry.$4, color: entry.$5, size: 20),
                  ),
                  title: Text(
                    entry.$2,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  subtitle: Text(
                    entry.$3,
                    style: const TextStyle(fontSize: 12, color: rrMuted),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: rrMuted,
                  ),
                  onTap: () => entry.$1 == 10
                      ? _openArchives(context, repository)
                      : onNavigate(entry.$1),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    ],
  );
}

Widget _metric(String label, String value, IconData icon, Color accent) => Card(
  margin: EdgeInsets.zero,
  color: Color.alphaBlend(accent.withValues(alpha: 0.08), Colors.white),
  child: Padding(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: accent, size: 21),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 21,
              color: rrInk,
            ),
          ),
        ),
        Text(label, style: TextStyle(color: accent, fontSize: 12)),
      ],
    ),
  ),
);
// ───────────────────────────── Shop Management ──────────────────────

class _Shop extends StatefulWidget {
  const _Shop({required this.repository, this.onBack});
  final AdminRepository repository;
  final VoidCallback? onBack;
  @override
  State<_Shop> createState() => _ShopState();
}

class _ShopState extends State<_Shop> {
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _hours = TextEditingController();
  final _deliveryFee = TextEditingController();
  final _announcement = TextEditingController();
  final _freeDeliveryMin = TextEditingController();
  bool _loaded = false;
  bool _saving = false;
  bool _picking = false;
  Uint8List? _preview;
  String? _pendingUrl;
  late final _shopStream = widget.repository.watchShop();

  Future<void> _pickLogo() async {
    setState(() => _picking = true);
    try {
      final file = await CloudinaryService().pickImage();
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      final decoded = await decodeImageFromList(bytes);
      decoded.dispose();
      if (!mounted) return;
      setState(() {
        _preview = bytes;
        _pendingUrl = null;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not open this photo. Please choose another image.'),
          backgroundColor: rrAlertRed,
        ));
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Widget _logoEditor(String url) {
    const fallback = Icon(Icons.storefront_outlined, size: 36, color: rrGreen);
    final photo = _preview;
    return Row(
      children: [
        Container(
          width: 76,
          height: 76,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: rrMint,
            borderRadius: BorderRadius.circular(18),
          ),
          child: photo != null
              ? Image.memory(photo, fit: BoxFit.contain)
              : url.isEmpty
              ? fallback
              : Image.network(url, fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => fallback),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Shop logo or photo',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              OutlinedButton.icon(
                onPressed: _saving || _picking ? null : _pickLogo,
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: Text(photo == null && url.isEmpty ? 'Add photo' : 'Change photo'),
              ),
              if (photo != null)
                TextButton.icon(
                  onPressed: _saving || _picking ? null : () => setState(() {
                    _preview = null;
                    _pendingUrl = null;
                  }),
                  icon: const Icon(Icons.undo, size: 16),
                  label: const Text('Discard change'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    _hours.dispose();
    _deliveryFee.dispose();
    _announcement.dispose();
    _freeDeliveryMin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _shopStream,
    builder: (context, s) {
      if (s.hasError) return _error(s.error!);
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final data = s.data!.data() ?? {};
      if (!_loaded) {
        _name.text = data['name'] as String? ?? 'RefillRonda Station';
        _address.text = data['address'] as String? ?? 'Matina, Davao City';
        _phone.text = data['phone'] as String? ?? '+63 968 408 9905';
        _hours.text =
            data['hours'] as String? ?? 'Mon - Sat: 8:00 AM - 5:30 PM';
        _deliveryFee.text = (data['deliveryFee'] ?? 40).toString();
        _announcement.text =
            data['announcement'] as String? ??
            'Eco-friendly doorstep refill service in Davao City.';
        _freeDeliveryMin.text = (data['freeDeliveryMin'] ?? 500).toString();
        _loaded = true;
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 26),
        children: [
          ShopHeading('Shop settings', onBack: widget.onBack),
          Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Store Information',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  _logoEditor(data['logoUrl'] as String? ?? ''),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _name,
                    decoration: const InputDecoration(
                      labelText: 'Store Name',
                      prefixIcon: Icon(Icons.storefront_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _address,
                    decoration: const InputDecoration(
                      labelText: 'Physical Hub Address',
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _phone,
                    decoration: const InputDecoration(
                      labelText: 'Contact Number',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _hours,
                    decoration: const InputDecoration(
                      labelText: 'Operating Schedule',
                      prefixIcon: Icon(Icons.access_time_outlined),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Delivery & Service Rates',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _deliveryFee,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Standard Doorstep Delivery Fee (₱)',
                      prefixIcon: Icon(Icons.local_shipping_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _freeDeliveryMin,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Free Delivery Minimum Spend (₱)',
                      prefixIcon: Icon(Icons.redeem_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _announcement,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Customer Store Announcement Banner',
                      prefixIcon: Icon(Icons.campaign_outlined),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.save_outlined),
            onPressed: _saving || _picking ? null
                : () async {
                    final problem = InputCheck.text(_name.text) != null
                        ? 'Enter a shop name of up to 150 characters.'
                        : InputCheck.text(_address.text, max: 300) != null
                        ? 'Enter a shop address of up to 300 characters.'
                        : !InputCheck.contact(_phone.text)
                        ? 'Enter a contact number with 7 to 15 digits.'
                        : InputCheck.text(_hours.text) != null
                        ? 'Enter shop hours in up to 150 characters.'
                        : !InputCheck.money(_deliveryFee.text, allowZero: true)
                        ? 'Enter a nonnegative delivery fee, such as 40.00.'
                        : !InputCheck.money(_freeDeliveryMin.text, allowZero: true)
                        ? 'Enter a valid free delivery minimum, such as 500.00.'
                        : null;
                    if (problem != null) {
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(SnackBar(backgroundColor: rrAlertRed, content: Text(problem)));
                      return;
                    }
                    setState(() => _saving = true);
                    try {
                      final photo = _preview;
                      if (photo != null) {
                        _pendingUrl ??= await CloudinaryService().uploadPhoto(
                          photo, folder: 'shop_logos',
                        );
                        if (!mounted) return;
                      }
                      await widget.repository.saveShop({
                        if (_pendingUrl != null) 'logoUrl': _pendingUrl,
                        'name': _name.text.trim(),
                        'address': _address.text.trim(),
                        'phone': _phone.text.trim(),
                        'hours': _hours.text.trim(),
                        'deliveryFee':
                            double.parse(_deliveryFee.text.trim()),
                        'freeDeliveryMin':
                            double.parse(_freeDeliveryMin.text.trim()),
                        'announcement': _announcement.text.trim(),
                      });
                      _preview = null;
                      _pendingUrl = null;
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: rrDeepGreen,
                            content: Text('Shop settings saved successfully.'),
                          ),
                        );
                      }
                    } on PhotoUploadFailure {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          backgroundColor: rrAlertRed,
                          content: Text('Photo upload failed. Check your connection and save again.'),
                        ));
                      }
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: rrAlertRed,
                            content: Text('Could not save shop details. Please try again.'),
                          ),
                        );
                      }
                    } finally {
                      if (mounted) setState(() => _saving = false);
                    }
                  },
            label: Text(_saving ? 'Saving…' : 'Save Shop Settings'),
          ),
        ],
      );
    },
  );
}

// ───────────────────────────── Customer Management ──────────────────

class _Customers extends StatefulWidget {
  const _Customers({required this.repository, this.onBack});
  final AdminRepository repository;
  final VoidCallback? onBack;
  @override
  State<_Customers> createState() => _CustomersState();
}

class _CustomersState extends State<_Customers> {
  String _search = '';

  Future<void> _changeAccess({
    required String id,
    required String name,
    required String email,
    required bool enable,
  }) async {
    final tone = enable ? AlertTone.success : AlertTone.danger;
    final icon = enable ? Icons.person_outline : Icons.person_off_outlined;
    final action = enable ? 'Enable account' : 'Disable account';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: tone.surface,
              child: Icon(icon, color: tone.ink),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '$action?',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (email.isNotEmpty) Text(email, style: const TextStyle(color: rrMuted)),
            const SizedBox(height: 16),
            Text(
              enable
                  ? 'This customer will be able to sign in again.'
                  : 'This customer will be signed out and cannot sign in again until you enable the account.',
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pop(dialogContext, false),
            icon: const Icon(Icons.close_rounded, size: 18),
            label: const Text('Cancel'),
          ),
          if (enable)
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialogContext, true),
              icon: Icon(icon, size: 18),
              label: Text(action),
            )
          else
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: tone.ink,
                side: BorderSide(color: tone.ink),
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              icon: Icon(icon, size: 18),
              label: Text(action),
            ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.repository.updateCustomer(id, {'isActive': enable});
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: rrAlertRed,
          content: Text('Could not update customer. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.repository.watchCustomers(),
    builder: (context, s) {
      if (s.hasError) return _error(s.error!);
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final allDocs = s.data!.where((doc) {
        final data = doc.data();
        final email = (data['email'] ?? data['emailAddress'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
        return doc.id != adminUid && email != adminEmail;
      }).toList();

      final docs = _search.isEmpty
          ? allDocs
          : allDocs.where((doc) {
              final data = doc.data();
              final name = (data['name'] ?? data['displayName'] ?? '')
                  .toString()
                  .toLowerCase();
              final email = (data['email'] ?? data['emailAddress'] ?? '')
                  .toString()
                  .toLowerCase();
              final phone = (data['phoneNumber'] ?? '')
                  .toString()
                  .toLowerCase();
              final query = _search.toLowerCase();
              return name.contains(query) ||
                  email.contains(query) ||
                  phone.contains(query) ||
                  RecordIds.profileCode(data).toLowerCase().contains(query);
            }).toList();

      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 26),
        children: [
          ShopHeading('Customers', onBack: widget.onBack),
          ShopCounts([
            (Icons.groups_outlined, 'All', allDocs.length, null),
            (
              Icons.person_outline_rounded,
              'Active',
              allDocs.where((d) => customerEnabled(d.data())).length,
              null,
            ),
            (
              Icons.person_off_outlined,
              'Disabled',
              allDocs.where((d) => !customerEnabled(d.data())).length,
              null,
            ),
          ], entryColors: const {'Disabled': rrAlertRed}),
          const SizedBox(height: 16),
          // Search bar
          TextField(
            decoration: InputDecoration(
              hintText: 'Search name, code, email or phone…',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE7EEEB)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE7EEEB)),
              ),
              contentPadding: const EdgeInsets.symmetric(
                vertical: 10,
                horizontal: 14,
              ),
            ),
            onChanged: (v) => setState(() => _search = v),
          ),
          const SizedBox(height: 8),
          Text(
            '${docs.length} customer${docs.length == 1 ? '' : 's'} found',
            style: const TextStyle(color: rrMuted, fontSize: 13),
          ),
          const SizedBox(height: 6),
          if (docs.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 32),
              child: Center(
                child: Text(
                  'No customers match your search.',
                  style: TextStyle(color: rrMuted),
                ),
              ),
            )
          else
            ...docs.map((d) {
              final m = d.data();
              final active = customerEnabled(m);
              final customerName =
                  m['name'] as String? ??
                  m['displayName'] as String? ??
                  'Customer';
              final email =
                  m['email'] as String? ?? m['emailAddress'] as String? ?? d.id;
              final phone = m['phoneNumber'] as String? ?? '';
              final joinDate = m['createdAt'];

              return Card(
                color: Colors.white,
                child: ExpansionTile(
                  leading: CircleAvatar(
                    backgroundColor: active ? rrMint : const Color(0xFFF5E6E6),
                    child: Icon(
                      active ? Icons.person_outline : Icons.person_off_outlined,
                      color: active ? rrGreen : Colors.redAccent,
                    ),
                  ),
                  title: Text(
                    customerName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(email),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (RecordIds.profileCode(m).isNotEmpty)
                            _infoRow(Icons.badge_outlined, 'Customer code', RecordIds.profileCode(m)),
                          if (phone.isNotEmpty)
                            _infoRow(Icons.phone_outlined, 'Phone', phone),
                          if (joinDate != null)
                            _infoRow(
                              Icons.calendar_today_outlined,
                              'Joined',
                              joinDate.toDate().toString().split(' ').first,
                            ),
                          _infoRow(
                            Icons.circle,
                            'Status',
                            active ? 'Active' : 'Disabled',
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Text(
                                'Account access',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              const Spacer(),
                              Switch(
                                value: active,
                                activeColor: rrGreen,
                                onChanged: (value) => _changeAccess(
                                  id: d.id,
                                  name: customerName,
                                  email: email == d.id ? '' : email,
                                  enable: value,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      );
    },
  );

  Widget _infoRow(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Icon(icon, size: 16, color: rrMuted),
        const SizedBox(width: 8),
        Text('$label: ', style: const TextStyle(color: rrMuted, fontSize: 13)),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
      ],
    ),
  );
}

// ───────────────────────────── Products ──────────────────────────────

// ───────────────────────────── Products & Variants ───────────────────

void _openArchives(BuildContext context, AdminRepository repository) {
  Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => ProductArchivesScreen(repository: repository),
  ));
}

class _Products extends StatefulWidget {
  const _Products({required this.repository});
  final AdminRepository repository;

  @override
  State<_Products> createState() => _ProductsState();
}

class _ProductsState extends State<_Products> {
  String _selectedCategory = 'All';
  String _searchQuery = '';
  final _searchController = TextEditingController();
  bool _syncingToCloud = false;
  late final _productStream = widget.repository.watchProducts();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _edit(
    BuildContext context, {
    String? id,
    Map<String, dynamic>? initial,
  }) async {
    final name = TextEditingController(text: initial?['name'] as String? ?? '');
    const categories = ['Home care', 'Kitchen', 'Laundry', 'Personal care'];
    String selectedCategory = initial?['category'] as String? ?? 'Home care';
    if (!categories.contains(selectedCategory)) {
      selectedCategory = categories.first;
    }

    final scent = TextEditingController(
      text: initial?['scent'] as String? ?? '',
    );
    final description = TextEditingController(
      text: initial?['description'] as String? ?? '',
    );

    const stockOptions = [
      'Available today',
      'In stock',
      'Low stock',
      'Out of stock',
    ];
    String selectedStock =
        (initial?['stockLabel'] ?? initial?['stock'] ?? 'Available today')
            .toString();
    if (!stockOptions.contains(selectedStock)) {
      selectedStock = stockOptions.first;
    }

    final initialPrices =
        (initial?['prices'] as List<dynamic>?)
            ?.map((e) => (e as num).toDouble())
            .toList() ??
        [50.0, 90.0, 160.0];

    final price500 = TextEditingController(
      text: initialPrices.isNotEmpty
          ? initialPrices[0].toStringAsFixed(0)
          : '50',
    );
    final price1L = TextEditingController(
      text: initialPrices.length > 1
          ? initialPrices[1].toStringAsFixed(0)
          : '90',
    );
    final price2L = TextEditingController(
      text: initialPrices.length > 2
          ? initialPrices[2].toStringAsFixed(0)
          : '160',
    );

    // Hidden imageUrl — not shown as a raw text field to the user
    String imageUrlValue =
        initial?['imageUrl'] as String? ?? initial?['image'] as String? ?? '';
    final cloudinary = CloudinaryService();
    final formKey = GlobalKey<FormState>();
    bool isUploading = false;
    String? uploadError;
    bool savingProduct = false;
    String? saveError;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          Future<void> pickAndUpload(ImageSource source) async {
            try {
              final picked = await cloudinary.pickImage(source: source);
              if (!dialogContext.mounted || picked == null) return;
              setDialogState(() {
                isUploading = true;
                uploadError = null;
              });
              final url = await cloudinary.uploadImageFile(
                File(picked.path),
                folder: 'products',
              );
              if (!dialogContext.mounted) return;
              setDialogState(() {
                imageUrlValue = url;
                isUploading = false;
              });
            } catch (_) {
              if (!dialogContext.mounted) return;
              setDialogState(() {
                isUploading = false;
                uploadError = 'Image upload failed. Please try again or continue without an image.';
              });
            }
          }

          Future<void> showImagePickerOptions() async {
            final source = await showModalBottomSheet<ImageSource>(
              context: ctx,
              showDragHandle: true,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              builder: (sheetContext) => SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Text(
                          'Add an image',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: rrInk,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: rrMint,
                          child: Icon(
                            Icons.photo_library_outlined,
                            color: rrGreen,
                          ),
                        ),
                        title: const Text('Choose from Gallery'),
                        subtitle: const Text('Select a photo from your device'),
                        onTap: () =>
                            Navigator.pop(sheetContext, ImageSource.gallery),
                      ),
                      ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: rrMint,
                          child: Icon(
                            Icons.camera_alt_outlined,
                            color: rrGreen,
                          ),
                        ),
                        title: const Text('Take a Photo'),
                        subtitle: const Text('Capture using device camera'),
                        onTap: () =>
                            Navigator.pop(sheetContext, ImageSource.camera),
                      ),
                    ],
                  ),
                ),
              ),
            );
            if (source != null) {
              await pickAndUpload(source);
            }
          }

          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 24,
            ),
            titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
            contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
            title: Text(
              id == null ? 'Add product / variant' : 'Edit product / variant',
            ),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Image preview & "Add an image" section
                    Center(
                      child: isUploading
                          ? Container(
                              width: 140,
                              height: 140,
                              decoration: BoxDecoration(
                                color: rrMint,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: rrGreen.withValues(alpha: 0.3),
                                ),
                              ),
                              child: const Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircularProgressIndicator(color: rrGreen),
                                    SizedBox(height: 10),
                                    Text(
                                      'Uploading…',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: rrGreen,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : imageUrlValue.isNotEmpty
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    width: 130,
                                    height: 130,
                                    color: rrMint,
                                    child: imageUrlValue.startsWith('http')
                                        ? Image.network(
                                            imageUrlValue,
                                            fit: BoxFit.contain,
                                            errorBuilder:
                                                (
                                                  context,
                                                  error,
                                                  stackTrace,
                                                ) => const Icon(
                                                  Icons.broken_image_outlined,
                                                  size: 40,
                                                  color: rrGreen,
                                                ),
                                          )
                                        : Image.asset(
                                            imageUrlValue,
                                            fit: BoxFit.contain,
                                            errorBuilder:
                                                (
                                                  context,
                                                  error,
                                                  stackTrace,
                                                ) => const Icon(
                                                  Icons.inventory_2_outlined,
                                                  size: 40,
                                                  color: rrGreen,
                                                ),
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: showImagePickerOptions,
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('Change'),
                                    ),
                                    const SizedBox(width: 8),
                                    TextButton.icon(
                                      onPressed: () => setDialogState(
                                        () => imageUrlValue = '',
                                      ),
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 16,
                                        color: Colors.redAccent,
                                      ),
                                      label: const Text(
                                        'Remove',
                                        style: TextStyle(
                                          color: Colors.redAccent,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            )
                          : InkWell(
                              onTap: showImagePickerOptions,
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 20,
                                  horizontal: 16,
                                ),
                                decoration: BoxDecoration(
                                  color: rrMint.withValues(alpha: 0.5),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: rrGreen.withValues(alpha: 0.4),
                                  ),
                                ),
                                child: const Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircleAvatar(
                                      radius: 26,
                                      backgroundColor: Colors.white,
                                      child: Icon(
                                        Icons.add_a_photo_outlined,
                                        color: rrGreen,
                                        size: 26,
                                      ),
                                    ),
                                    SizedBox(height: 8),
                                    Text(
                                      'Add an image',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: rrInk,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Tap to choose from gallery or camera',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: rrMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    ),
                    if (uploadError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          uploadError!,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.red,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Form(
                      key: formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextFormField(
                            controller: name,
                            decoration: const InputDecoration(
                              labelText: 'Product / Variant name *',
                              hintText: 'e.g. Dishwashing Liquid',
                            ),
                            validator: (v) => InputCheck.text(v, max: 100),
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            value: selectedCategory,
                            decoration: const InputDecoration(
                              labelText: 'Category *',
                              prefixIcon: Icon(
                                Icons.category_outlined,
                                size: 20,
                              ),
                            ),
                            items: categories
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(c),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setDialogState(() => selectedCategory = v);
                              }
                            },
                            validator: (v) => (v == null || v.isEmpty)
                                ? 'Category is required'
                                : null,
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: scent,
                            decoration: const InputDecoration(
                              labelText: 'Scent or variety *',
                              hintText: 'e.g. Calamansi, Lemon, Honey Oat',
                            ),
                            validator: (v) => InputCheck.text(v, max: 100),
                          ),
                          const SizedBox(height: 14),
                          // ── Separate price inputs for each bottle size ──
                          const Text(
                            'Prices by Bottle Size *',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: rrInk,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: price500,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: const InputDecoration(
                                    labelText: '500 mL',
                                    prefixText: '₱ ',
                                    hintText: '50',
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 12,
                                    ),
                                  ),
                                  validator: InputCheck.price,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: price1L,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: const InputDecoration(
                                    labelText: '1 L',
                                    prefixText: '₱ ',
                                    hintText: '90',
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 12,
                                    ),
                                  ),
                                  validator: InputCheck.price,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: price2L,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: const InputDecoration(
                                    labelText: '2 L',
                                    prefixText: '₱ ',
                                    hintText: '160',
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 12,
                                    ),
                                  ),
                                  validator: InputCheck.price,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: selectedStock,
                            decoration: const InputDecoration(
                              labelText: 'Stock status *',
                              prefixIcon: Icon(
                                Icons.inventory_outlined,
                                size: 20,
                              ),
                            ),
                            items: stockOptions
                                .map(
                                  (s) => DropdownMenuItem(
                                    value: s,
                                    child: Text(s),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setDialogState(() => selectedStock = v);
                              }
                            },
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: description,
                            maxLength: 1000,
                            decoration: const InputDecoration(
                              labelText: 'Description (optional)',
                            ),
                            maxLines: 2,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              if (saveError != null) Text(saveError!, style: const TextStyle(color: rrAlertRed)),
              TextButton.icon(
                onPressed: savingProduct ? null : () => Navigator.pop(ctx),
                icon: const Icon(Icons.close_rounded, size: 18), label: const Text('Cancel'),
              ),
              FilledButton.icon(
                onPressed: isUploading || savingProduct
                    ? null
                    : () async {
                        if (savingProduct || !InputCheck.validate(formKey.currentState!)) {
                          return;
                        }
                        final p500 = double.parse(price500.text.trim());
                        final p1L = double.parse(price1L.text.trim());
                        final p2L = double.parse(price2L.text.trim());
                        setDialogState(() {
                          savingProduct = true;
                          saveError = null;
                        });
                        final priceList = [p500, p1L, p2L];

                        try {
                          await widget.repository.saveProduct(id, {
                            'name': name.text.trim(),
                            'category': selectedCategory,
                            'scent': scent.text.trim(),
                            'prices': priceList,
                            'stockLabel': selectedStock,
                            'description': description.text.trim(),
                            'imageUrl': imageUrlValue,
                            'isActive': true,
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                        } catch (_) {
                          if (dialogContext.mounted) {
                            setDialogState(() {
                              savingProduct = false;
                              saveError = 'Could not save product. Please try again.';
                            });
                          }
                        }
                      },
                icon: const Icon(Icons.save_outlined, size: 18), label: Text(savingProduct ? 'Saving…' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _productStream,
    builder: (context, s) {
      if (s.hasError) return _error(s.error!);
      if (!s.hasData) return const Center(child: CircularProgressIndicator());

      final inventory = ProductInventory.fromRecords({
        for (final doc in s.data!) doc.id: doc.data(),
      });
      final allItems = inventory.active;

      // Compute category counts
      final categoryCounts = <String, int>{'All': allItems.length};
      for (final item in allItems) {
        final cat = item.product.category;
        categoryCounts[cat] = (categoryCounts[cat] ?? 0) + 1;
      }

      // Filter by category
      var filteredItems = _selectedCategory == 'All'
          ? allItems
          : allItems
                .where((item) => item.product.category == _selectedCategory)
                .toList();

      // Filter by search query
      if (_searchQuery.trim().isNotEmpty) {
        final query = _searchQuery.trim().toLowerCase();
        filteredItems = filteredItems.where((item) {
          final p = item.product;
          return p.id.toLowerCase().contains(query) ||
              p.name.toLowerCase().contains(query) ||
              p.scent.toLowerCase().contains(query) ||
              p.category.toLowerCase().contains(query);
        }).toList();
      }

      Future<void> confirmArchive(
        InventoryItem item,
      ) async {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Archive variant / product?'),
            content: Text(
              'Are you sure you want to archive "${item.product.name}"?\n'
              'It will move to Archives and disappear from the customer catalog.',
            ),
            actions: [
              TextButton.icon(
                onPressed: () => Navigator.pop(ctx, false),
                icon: const Icon(Icons.close_rounded, size: 18), label: const Text('Cancel'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.archive_outlined, size: 18), label: const Text('Archive'),
              ),
            ],
          ),
        );

        if (confirmed == true) {
          try {
            await widget.repository.setProductArchived(item, archived: true);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: rrDeepGreen,
                  content: Text('"${item.product.name}" has been archived.'),
                ),
              );
            }
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: rrAlertRed,
                  content: Text('Could not archive product. Please try again.'),
                ),
              );
            }
          }
        }
      }

      const categories = [
        'All',
        'Kitchen',
        'Laundry',
        'Personal care',
        'Home care',
      ];

      return Scaffold(
        backgroundColor: rrCanvas,
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _edit(context),
          icon: const Icon(Icons.add),
          label: const Text('Add product'),
        ),
        body: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: Container(
              color: rrCanvas,
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
              child: Column(
                children: [
                  if (MediaQuery.viewInsetsOf(context).bottom == 0)
                    ShopHeading(
                      'Products',
                      eyebrow: 'Inventory   ·   ${allItems.length} varieties',
                      action: OutlinedButton.icon(
                        onPressed: () => _openArchives(context, widget.repository),
                        icon: const Icon(Icons.archive_outlined, size: 17),
                        label: Text('Archives (${inventory.archived.length})'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: rrAlertAmber,
                          backgroundColor: AlertTone.warning.surface,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          side: BorderSide.none,
                        ),
                      ),
                    ),
                  if (s.data!.isEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: rrMint,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: rrGreen.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.cloud_upload_outlined,
                            color: rrGreen,
                            size: 24,
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Sync Products to Firestore',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: rrInk,
                                  ),
                                ),
                                Text(
                                  'Upload default products to your Firebase database.',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: rrMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: rrGreen,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: _syncingToCloud
                                ? null
                                : () async {
                                    setState(() => _syncingToCloud = true);
                                    try {
                                      await widget.repository
                                          .seedDefaultProducts();
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                              const SnackBar(
                                                backgroundColor: rrDeepGreen,
                                                content: Text(
                                                  'Products uploaded to Firestore successfully!',
                                                ),
                                              ),
                                            );
                                      }
                                    } catch (_) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                              SnackBar(
                                                backgroundColor: rrAlertRed,
                                                content: Text(
                                                  'Failed to sync products. Please try again.',
                                                ),
                                              ),
                                            );
                                      }
                                    } finally {
                                      if (mounted)
                                        setState(() => _syncingToCloud = false);
                                    }
                                  },
                            icon: _syncingToCloud
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.sync_rounded, size: 16),
                            label: Text(
                                    _syncingToCloud ? 'Syncing…' : 'Sync now',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search name, scent or product ID',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: const Color(0xFFF7FAF8),
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFE7EEEB)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFE7EEEB)),
                      ),
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                  const SizedBox(height: 10),
                  ShopFilters(
                    iconFor: categoryIcon,
                    counts: {
                      for (final cat in {...categories, ...categoryCounts.keys})
                        cat: categoryCounts[cat] ?? 0,
                    },
                    selected: _selectedCategory,
                    onSelected: (cat) =>
                        setState(() => _selectedCategory = cat),
                  ),
                ],
              ),
            )),
            SliverToBoxAdapter(child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: [
                  Text(
                    '${filteredItems.length} variant${filteredItems.length == 1 ? '' : 's'} available',
                    style: const TextStyle(
                      color: rrMuted,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  const Spacer(),
                  if (_searchQuery.isNotEmpty || _selectedCategory != 'All')
                    TextButton.icon(
                      icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                          _selectedCategory = 'All';
                        });
                      },
                      label: const Text(
                        'Reset filters',
                        style: TextStyle(
                          color: rrGreen,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
            )),
            // ── Product Variants List ──
            if (filteredItems.isEmpty) SliverToBoxAdapter(child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.search_off_outlined,
                              size: 48,
                              color: rrMuted,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _searchQuery.isNotEmpty
                                  ? 'No variants match "$_searchQuery".'
                                  : 'No products in $_selectedCategory.',
                              style: const TextStyle(
                                color: rrMuted,
                                fontSize: 14,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    )) else SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                      sliver: SliverList.builder(
                      itemCount: filteredItems.length,
                      itemBuilder: (context, index) {
                        final item = filteredItems[index];
                        final m = item.data;
                        final p = item.product;
                        final prices = p.prices;
                        final name = p.name
                            .replaceFirst(' - ${p.scent}', '')
                            .replaceFirst(' – ${p.scent}', '');
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          margin: const EdgeInsets.symmetric(
                            vertical: 5,
                            horizontal: 4,
                          ),
                          color: Colors.white,
                          child: ListTile(
                            contentPadding: const EdgeInsets.fromLTRB(
                              12,
                              8,
                              4,
                              8,
                            ),
                            horizontalTitleGap: 10,
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(13),
                              child: SizedBox.square(
                                dimension: 54,
                                child: buildProductImage(
                                  product: p,
                                  iconSize: 30,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                            title: Text(
                              name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: rrInk,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  [
                                    if (p.id.startsWith('PROD-')) p.id,
                                    p.category,
                                    if (p.scent.isNotEmpty) p.scent,
                                  ].join(' · '),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: rrMuted,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    for (
                                      var i = 0;
                                      i < min(prices.length, 3);
                                      i++
                                    )
                                      Text(
                                        '${const ['500 mL', '1 L', '2 L'][i]}  ₱${prices[i].toStringAsFixed(prices[i] % 1 == 0 ? 0 : 2)}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: rrDeepGreen,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 7),
                                _stockChip(p.stock),
                              ],
                            ),
                            onTap: () =>
                                _edit(context, id: item.id, initial: m),
                            trailing: PopupMenuButton<String>(
                              tooltip: 'Options',
                              onSelected: (v) {
                                if (v == 'hide') {
                                  confirmArchive(item);
                                } else if (v == 'edit') {
                                  _edit(context, id: item.id, initial: m);
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.edit_outlined,
                                        size: 20,
                                        color: rrGreen,
                                      ),
                                      SizedBox(width: 10),
                                      Text('Edit variant'),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'hide',
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.archive_outlined,
                                        size: 20,
                                        color: Colors.redAccent,
                                      ),
                                      SizedBox(width: 10),
                                      Text(
                                        'Archive variant',
                                        style: TextStyle(
                                          color: Colors.redAccent,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      );
    },
  );

  Widget _stockChip(String stock) {
    final urgent = needsRestock({'stock': stock});
    final low = stock.toLowerCase().contains('low');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: low ? const Color(0xFFFFF3C4) : urgent ? AlertTone.danger.surface : rrMint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        urgent && !stock.endsWith('!') ? '$stock!' : stock,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: low ? rrAlertAmber : urgent ? adminRed : rrDeepGreen,
        ),
      ),
    );
  }
}


Color _statusColor(String status) => AlertTone.forOrder(status).ink;

class _Orders extends StatefulWidget {
  const _Orders({
    required this.repository,
    this.deliveriesOnly = false,
    this.onBack,
  });
  final AdminRepository repository;
  final bool deliveriesOnly;
  final VoidCallback? onBack;
  @override
  State<_Orders> createState() => _OrdersState();
}

class _OrdersState extends State<_Orders> {
  String _filter = 'All';
  late final _orders = widget.repository.watchOrders();
  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _orders,
    builder: (context, s) {
      if (s.hasError) return _error(s.error!);
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final deliveriesOnly = widget.deliveriesOnly;
      final repository = widget.repository;
      final all =
          s.data!
              .where(
                (d) =>
                    !deliveriesOnly ||
                    (d.data()['fulfillmentMethod'] ?? '')
                        .toString()
                        .toLowerCase()
                        .contains('deliver'),
              )
              .toList()
            ..sort(_newestFirst);
      String group(_ShopDoc d) =>
          OrderGroup.forStatus(d.data()['status'] as String? ?? 'Placed').label;

      final docs = all
          .where((d) => _filter == 'All' || group(d) == _filter)
          .toList();
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        children: [
          ShopHeading(
            deliveriesOnly ? 'Deliveries' : 'Orders',
            onBack: widget.onBack,
            eyebrow: 'Fulfillment   ·   ${all.length} total',
          ),
          ShopFilters(
            tones: {
              for (final item in OrderGroup.values) item.label: item.tone,
            },
            counts: {
              'All': all.length,
              for (final item in OrderGroup.values)
                item.label: all.where((d) => group(d) == item.label).length,
            },
            selected: _filter,
            onSelected: (value) => setState(() => _filter = value),
          ),
          const SizedBox(height: 12),
          if (docs.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 32),
              child: _empty(
                _filter != 'All'
                    ? 'No orders in this group.'
                    : deliveriesOnly
                    ? 'No delivery orders yet.'
                    : 'No customer orders yet.',
              ),
            )
          else
            ...docs.map((d) {
              final m = d.data();
              final status = m['status'] as String? ?? 'Placed';
              final items = (m['items'] as List<dynamic>? ?? const [])
                  .whereType<Map>()
                  .map(
                    (e) =>
                        '${e['productName'] ?? 'Product'} ${e['size'] ?? ''}',
                  )
                  .join(', ');
              final fulfillment = m['fulfillmentMethod'] as String? ?? 'Pickup';
              final address = m['address'] as String? ?? '';
              final order = RefillOrder.fromSnapshot(d);

              return Card(
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 12),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => openOrderDetails(context, order, admin: true),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: AlertTone.forOrder(status)
                                  .surface,
                              radius: 18,
                              child: Icon(
                                deliveriesOnly
                                    ? Icons.local_shipping_outlined
                                    : Icons.shopping_bag_outlined,
                                color: AlertTone.forOrder(status).ink,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    order.id,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Text(
                                    fulfillment,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: rrMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AlertTone.forOrder(status).surface,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                status,
                                style: TextStyle(
                                  color: AlertTone.forOrder(status).ink,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                            const Icon(Icons.chevron_right, color: rrGreen),
                          ],
                        ),
                        const Divider(height: 20),
                        if (order.schedule.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.schedule_rounded,
                                  size: 15,
                                  color: rrDeepGreen,
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    order.schedule,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: rrDeepGreen,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (address.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 14,
                                  color: rrMuted,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    address,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: rrMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Text(
                          items.isNotEmpty ? items : 'No items',
                          style: const TextStyle(fontSize: 13),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (m['paymentMethod'] == 'GCash' &&
                            m['hasGCashProof'] == true)
                          TextButton.icon(
                            icon: const Icon(
                              Icons.receipt_long_outlined,
                              size: 18,
                            ),
                            label: const Text('View GCash screenshot'),
                            onPressed: () => showGCashProof(
                              context,
                              loadGCashProof(d.reference),
                            ),
                          ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                peso(order.total),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: rrDeepGreen,
                                  fontSize: 17,
                                ),
                              ),
                              SizedBox(
                                height: 40,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    textStyle: const TextStyle(fontSize: 12),
                                  ),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 14,
                                  ),
                                  label: const Text('Update status'),
                                  onPressed: status == 'Cancelled'
                                      ? null
                                      : () => showAdminOrderStatus(
                                          context,
                                          order,
                                          (next, reason) => repository.updateOrder(
                                            d.reference,
                                            next,
                                            cancellationReason: reason,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      );
    },
  );
}

class _Containers extends StatefulWidget {
  const _Containers({required this.repository, this.onBack});
  final AdminRepository repository;
  final VoidCallback? onBack;
  @override
  State<_Containers> createState() => _ContainersState();
}

class _ContainersState extends State<_Containers> {
  AdminRepository get repository => widget.repository;
  late final _records = repository.watchContainers();
  String _filter = 'All';
  Future<void> _scanBottleQr(BuildContext context) async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const BottleQrScannerScreen()),
    );
    if (code == null || code.trim().isEmpty || !context.mounted) return;

    // A bottle can be added or returned while the scanner is open.
    final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
    try {
      docs = await repository.watchContainers().first;
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: rrAlertRed,
            content: Text('Unable to check bottle records. Try again.'),
          ),
        );
      }
      return;
    }
    if (!context.mounted) return;
    final matches = docs
        .where((doc) => BottleRecord.matchesCode(
          doc.id, code,
          borrowedAt: doc.data()['borrowedAt'] as Timestamp?,
          legacyId: doc.data()['legacyBottleId'] as String?,
          previousId: doc.data()['previousBottleId'] as String?,
        ))
        .take(2)
        .toList();
    if (matches.length != 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: rrAlertAmber,
          content: Text(
            matches.isEmpty
                ? 'Bottle not found. Check the ID or scan the return pass again.'
                : 'More than one bottle matches. Check the full ID and order in Reusable Containers.',
          ),
        ),
      );
      return;
    }

    final match = matches.single;
    final data = match.data();
    final status = data['status'] as String? ?? 'Borrowed';
    if (status.trim().toLowerCase() == 'returned') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: rrAlertBlue,
          content: Text('This bottle is already marked as Returned.'),
        ),
      );
      return;
    }

    final productName = data['productName'] as String? ?? 'Reusable bottle';
    final size = data['size'] as String? ?? '1 L';
    final orderId = data['orderId'] as String? ?? '';
    final shortOrderId = orderId.isEmpty ? '—' : RefillOrder.displayId(orderId);
    await _confirmReturn(
      context,
      match.reference,
      productName,
      size,
      shortOrderId,
    );
  }

  Widget _bottleIdHighlight(String id) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF4CE),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      'Bottle ID: $id',
      style: const TextStyle(
        color: Color(0xFF896400),
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  Future<void> _confirmReturn(
    BuildContext context,
    DocumentReference<Map<String, dynamic>> ref,
    String productName,
    String size,
    String orderId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Row(
          children: [
            Icon(Icons.recycling_outlined, color: rrGreen),
            SizedBox(width: 8),
            Expanded(child: Text('Confirm Return')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Mark "$productName ($size)" from order $orderId as returned?'),
            const SizedBox(height: 12),
            _bottleIdHighlight(ref.id),
            const SizedBox(height: 16),
            const Text(
              'This confirms the customer returned the reusable bottle and it has been inspected by staff.',
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pop(ctx, false),
            icon: const Icon(Icons.close_rounded, size: 18), label: const Text('Cancel'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: rrGreen),
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.assignment_turned_in_outlined, size: 18), label: const Text('Confirm Return'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await repository.updateContainer(ref, 'Returned');
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: rrDeepGreen,
              content: Text(
                'Container for Order #$orderId marked as returned.',
              ),
            ),
          );
        }
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: rrAlertRed,
              content: Text('Could not update container. Please try again.'),
            ),
          );
        }
      }
    }
  }

  Future<void> _undoReturn(
    BuildContext context,
    DocumentReference<Map<String, dynamic>> ref,
    String productName,
    String orderId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        title: const Row(children: [
          CircleAvatar(backgroundColor: rrMint, child: Icon(Icons.assignment_return_outlined, color: rrDeepGreen)),
          SizedBox(width: 12),
          Expanded(child: Text('Correct bottle return', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: rrInk))),
        ]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(productName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: rrInk)),
            const SizedBox(height: 4),
            Text('Order $orderId', style: const TextStyle(color: rrMuted)),
            const SizedBox(height: 12),
            _bottleIdHighlight(ref.id),
            const SizedBox(height: 16),
            const Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Chip(avatar: Icon(Icons.check_circle_outline, size: 16, color: rrDeepGreen), label: Text('Returned'), backgroundColor: rrMint),
              Icon(Icons.arrow_forward_rounded, size: 18, color: rrMuted),
              Chip(avatar: Icon(Icons.outbox_outlined, size: 16, color: rrAlertBlue), label: Text('On loan'), backgroundColor: Color(0xFFE9F3FF)),
            ]),
            const SizedBox(height: 12),
            const Text('Use this correction if the return was recorded by mistake and the customer still has the bottle.'),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pop(ctx, false),
            icon: const Icon(Icons.close_rounded, size: 18), label: const Text('Keep returned'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: rrGreen),
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.outbox_outlined, size: 18), label: const Text('Mark as on loan again'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await repository.updateContainer(ref, 'Borrowed');
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: rrAlertBlue,
              content: Text(
                'Container for Order #$orderId marked as on loan again.',
              ),
            ),
          );
        }
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: rrAlertRed,
              content: Text('Could not update container. Please try again.'),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _records,
    builder: (context, s) {
      if (s.hasError) return _error(s.error!);
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final all = s.data!;
      String labelFor(_ShopDoc doc) => bottleStatusLabel(doc.data()['status']?.toString());
      final docs = all.where((d) => _filter == 'All' || labelFor(d) == _filter).toList();
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        children: [
          ShopHeading(
            'Containers',
            eyebrow: 'Bottle returns',
            onBack: widget.onBack,
          ),
          FilledButton.icon(
            onPressed: () => _scanBottleQr(context),
            style: FilledButton.styleFrom(backgroundColor: rrGreen),
            icon: const Icon(Icons.qr_code_scanner_rounded, size: 20),
            label: const Text('Scan QR'),
          ),
          const SizedBox(height: 12),
          ShopFilters(
            tones: bottleStatusTones,
            counts: {
              'All': all.length,
              for (final label in bottleStatusTones.keys)
                if (label != 'Requested' || _filter == label || all.any((d) => labelFor(d) == label))
                  label: all.where((d) => labelFor(d) == label).length,
            },
            selected: _filter,
            onSelected: (value) => setState(() => _filter = value),
          ),
          const SizedBox(height: 12),
          if (docs.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 32),
              child: _empty(
                _filter == 'All'
                    ? 'No reusable containers have been borrowed yet.'
                    : 'No bottles in this group.',
              ),
            )
          else
            ...docs.map((d) {
              final m = d.data();
              final bottle = BottleRecord.fromMap(d.id, m);
              final status = bottle.status;
              final isReturned = status.trim().toLowerCase() == 'returned';
              final productName = bottle.productName;
              final size = bottle.size;
              final shortOrderId = bottle.orderId.isEmpty
                  ? '—'
                  : RefillOrder.displayId(bottle.orderId);
              final returnDue = bottle.returnDue;
              final statusLabel = labelFor(d);
              final tone = bottleStatusTones[statusLabel] ?? AlertTone.info;

              return Card(
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 15, 16, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 19,
                            backgroundColor: rrMint,
                            child: Icon(
                              isReturned
                                  ? Icons.check_circle_rounded
                                  : Icons.recycling_rounded,
                              size: 20,
                              color: rrDeepGreen,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  productName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                    color: rrInk,
                                  ),
                                ),
                                Text(
                                  '$shortOrderId · $size',
                                  style: const TextStyle(
                                    color: rrMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: tone.surface,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              child: Text(
                                statusLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: tone.ink,
                                ),
                              ),
                            ),
                          ),
                          Text(
                            'Code ${bottle.shortCode}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: rrInk,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Due $returnDue · ₱${bottle.deposit} deposit',
                        style: const TextStyle(fontSize: 12, color: rrMuted),
                      ),
                      const Divider(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          alignment: WrapAlignment.start,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          children: [
                            if (isReturned)
                              OutlinedButton.icon(
                                icon: const Icon(Icons.undo_rounded, size: 16),
                                label: const Text('Mark as on loan again', textAlign: TextAlign.center),
                                onPressed: () => _undoReturn(
                                  context,
                                  d.reference,
                                  productName,
                                  shortOrderId,
                                ),
                              )
                            else
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.check_circle_outline,
                                  size: 16,
                                ),
                                label: const Text('Return'),
                                onPressed: () => _confirmReturn(
                                  context,
                                  d.reference,
                                  productName,
                                  size,
                                  shortOrderId,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      );
    },
  );
}

class _Reports extends StatefulWidget {
  const _Reports({required this.repository, this.onBack});
  final AdminRepository repository;
  final VoidCallback? onBack;

  @override
  State<_Reports> createState() => _ReportsState();
}

class _ReportsState extends State<_Reports> {
  ReportType _selectedType = ReportType.sales;
  String? _selectedPreset = 'All Time';
  DateTime? _startDate;
  DateTime? _endDate;
  String _selectedShop = 'All Shops';
  bool _isGenerating = false;

  void _setDatePreset(String preset) {
    final now = DateTime.now();
    setState(() {
      _selectedPreset = preset;
      switch (preset) {
        case 'All Time':
          _startDate = null;
          _endDate = null;
          break;
        case 'Today':
          _startDate = DateTime(now.year, now.month, now.day);
          _endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
          break;
        case 'This Week':
          final monday = now.subtract(Duration(days: now.weekday - 1));
          _startDate = DateTime(monday.year, monday.month, monday.day);
          _endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
          break;
        case 'This Month':
          _startDate = DateTime(now.year, now.month, 1);
          _endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
          break;
      }
    });
  }

  String _formatDisplayDate(DateTime? dt) {
    if (dt == null) return 'Not set';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.repository.watchOrders(),
    builder: (context, orderSnap) {
      if (orderSnap.hasError) return _error(orderSnap.error!);
      if (!orderSnap.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final allOrders = orderSnap.data!;

      return StreamBuilder(
        stream: widget.repository.watchCustomers(),
        builder: (context, custSnap) {
          return StreamBuilder(
            stream: widget.repository.watchContainers(),
            builder: (context, contSnap) {
              return StreamBuilder(
                stream: widget.repository.watchProducts(),
                builder: (context, prodSnap) {
                  return StreamBuilder(
                    stream: widget.repository.watchShop(),
                    builder: (context, shopSnap) {
                      final shopData = shopSnap.hasData
                          ? (shopSnap.data!.data() ?? {})
                          : <String, dynamic>{};
                      final prodDocs = prodSnap.hasData
                          ? prodSnap.data!
                          : <QueryDocumentSnapshot<Map<String, dynamic>>>[];
                      final custDocs = custSnap.hasData
                          ? custSnap.data!
                          : <QueryDocumentSnapshot<Map<String, dynamic>>>[];
                      final contDocs = contSnap.hasData
                          ? contSnap.data!
                          : <QueryDocumentSnapshot<Map<String, dynamic>>>[];

                      // ── compute metrics ──
                      final totalOrders = allOrders.length;
                      final completedOrders = allOrders
                          .where((d) => RefillOrder.isCompleted(d.data()['status']))
                          .toList();
                      final revenue = completedOrders.fold<double>(
                        0,
                        (totalSoFar, d) =>
                            totalSoFar +
                            ((d.data()['subtotal'] as num?)?.toDouble() ?? 0),
                      );
                      final totalRevenue = allOrders.fold<double>(
                        0,
                        (totalSoFar, d) =>
                            totalSoFar +
                            ((d.data()['subtotal'] as num?)?.toDouble() ?? 0),
                      );
                      final avgOrder = totalOrders > 0
                          ? totalRevenue / totalOrders
                          : 0.0;

                      // Orders by status
                      final statusCounts = <String, int>{};
                      for (final d in allOrders) {
                        final st = d.data()['status'] as String? ?? 'Placed';
                        statusCounts[st] = (statusCounts[st] ?? 0) + 1;
                      }

                      // Top selling products
                      final productSales = <String, int>{};
                      final productRevenue = <String, double>{};
                      final categorySales = <String, double>{};
                      for (final d in allOrders) {
                        final data = d.data();
                        final itemsList =
                            data['items'] as List<dynamic>? ?? const [];
                        for (final item in itemsList.whereType<Map>()) {
                          final pName =
                              item['productName'] as String? ?? 'Unknown';
                          final qty = (item['quantity'] as num?)?.toInt() ?? 1;
                          final pPrice =
                              (item['price'] as num?)?.toDouble() ?? 0;
                          productSales[pName] =
                              (productSales[pName] ?? 0) + qty;
                          productRevenue[pName] =
                              (productRevenue[pName] ?? 0) + (pPrice * qty);
                          String cat = 'Other';
                          final lower = pName.toLowerCase();
                          if (lower.contains('dish') ||
                              lower.contains('degreaser')) {
                            cat = 'Kitchen';
                          } else if (lower.contains('laundry') ||
                              lower.contains('conditioner') ||
                              lower.contains('freshener')) {
                            cat = 'Laundry';
                          } else if (lower.contains('soap') ||
                              lower.contains('shampoo') ||
                              lower.contains('body') ||
                              lower.contains('sanitizer')) {
                            cat = 'Personal care';
                          }
                          categorySales[cat] =
                              (categorySales[cat] ?? 0) + (pPrice * qty);
                        }
                      }

                      final topProducts = productSales.entries.toList()
                        ..sort((a, b) => b.value.compareTo(a.value));

                      // Fulfillment breakdown
                      int pickupCount = 0;
                      int deliveryCount = 0;
                      for (final d in allOrders) {
                        final method =
                            (d.data()['fulfillmentMethod'] as String? ??
                                    'Pickup')
                                .toLowerCase();
                        if (method.contains('deliver')) {
                          deliveryCount++;
                        } else {
                          pickupCount++;
                        }
                      }

                      // Customer count
                      final customerCount = custDocs.where((doc) {
                        final data = doc.data();
                        final email =
                            (data['email'] ?? data['emailAddress'] ?? '')
                                .toString()
                                .trim()
                                .toLowerCase();
                        return doc.id != adminUid && email != adminEmail;
                      }).length;

                      // Container stats
                      final totalContainers = contDocs.length;
                      final returned = contDocs
                          .where((d) => d.data()['status'] == 'Returned')
                          .length;
                      final borrowed = totalContainers - returned;
                      final returnRate = totalContainers > 0
                          ? (returned / totalContainers * 100).toStringAsFixed(
                              1,
                            )
                          : '0.0';

                      return ListView(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                        children: [
                          ShopHeading(
                            'Reports & analytics',
                            onBack: widget.onBack,
                          ),
                          // ── Report Generator Controls ──
                          Card(
                            color: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: const BorderSide(color: Color(0xFFE2ECE6)),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: rrMint,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.picture_as_pdf_outlined,
                                          color: rrGreen,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      const Text(
                                        'Official Report Generator',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: rrInk,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),

                                  // 1. Report Type Selection
                                  const Text(
                                    '1. SELECT REPORT CATEGORY',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: rrGreen,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: ReportType.values.map((type) {
                                        final isSel = _selectedType == type;
                                        IconData icon;
                                        switch (type) {
                                          case ReportType.sales:
                                            icon = Icons.payments_outlined;
                                            break;
                                          case ReportType.inventory:
                                            icon = Icons.inventory_2_outlined;
                                            break;
                                          case ReportType.orders:
                                            icon = Icons.receipt_long_outlined;
                                            break;
                                          case ReportType.customers:
                                            icon = Icons.people_outline;
                                            break;
                                          case ReportType.refillActivity:
                                            icon = Icons.recycling_outlined;
                                            break;
                                        }

                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            right: 8,
                                          ),
                                          child: ChoiceChip(
                                            showCheckmark: false,
                                            avatar: Icon(
                                              icon,
                                              size: 16,
                                              color: isSel
                                                  ? Colors.white
                                                  : rrGreen,
                                            ),
                                            label: Text(type.title),
                                            selected: isSel,
                                            selectedColor: rrGreen,
                                            backgroundColor: Colors.white,
                                            labelStyle: TextStyle(
                                              fontSize: 12,
                                              fontWeight: isSel
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              color: isSel
                                                  ? Colors.white
                                                  : rrInk,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              side: BorderSide(
                                                color: isSel
                                                    ? rrGreen
                                                    : const Color(0xFFDCE8E2),
                                              ),
                                            ),
                                            onSelected: (_) => setState(
                                              () => _selectedType = type,
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _selectedType.description,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: rrMuted,
                                    ),
                                  ),
                                  const Divider(height: 24),

                                  // 2. Date Range Filters
                                  const Text(
                                    '2. REPORTING PERIOD',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: rrGreen,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children:
                                        [
                                          'All Time',
                                          'Today',
                                          'This Week',
                                          'This Month',
                                        ].map((preset) {
                                          final selected = _selectedPreset == preset;
                                          return ChoiceChip(
                                            selected: selected,
                                            showCheckmark: false,
                                            avatar: Icon(Icons.date_range_outlined, size: 15, color: selected ? Colors.white : rrMuted),
                                            label: Text(preset),
                                            labelStyle: TextStyle(fontSize: 11, fontWeight: selected ? FontWeight.w700 : FontWeight.w600, color: selected ? Colors.white : rrInk),
                                            backgroundColor: Colors.white,
                                            selectedColor: rrGreen,
                                            side: BorderSide(color: selected ? rrGreen : const Color(0xFFDCE8E2)),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                            onSelected: (_) => _setDatePreset(preset),
                                          );
                                        }).toList(),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: InkWell(
                                          onTap: () async {
                                            final picked = await showDatePicker(
                                              context: context,
                                              initialDate:
                                                  _startDate ?? DateTime.now(),
                                              firstDate: DateTime(2023),
                                              lastDate: DateTime.now(),
                                            );
                                            if (picked != null) {
                                              setState(
                                                () {
                                                _startDate = picked;
                                                _selectedPreset = null;
                                              },
                                              );
                                            }
                                          },
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 10,
                                            ),
                                            decoration: BoxDecoration(
                                              border: Border.all(
                                                color: const Color(0xFFDCE8E2),
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.calendar_today_outlined,
                                                  size: 16,
                                                  color: rrGreen,
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      const Text(
                                                        'From Date',
                                                        style: TextStyle(
                                                          fontSize: 10,
                                                          color: rrMuted,
                                                        ),
                                                      ),
                                                      Text(
                                                        _formatDisplayDate(
                                                          _startDate,
                                                        ),
                                                        style: const TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: InkWell(
                                          onTap: () async {
                                            final picked = await showDatePicker(
                                              context: context,
                                              initialDate:
                                                  _endDate ?? DateTime.now(),
                                              firstDate: DateTime(2023),
                                              lastDate: DateTime.now(),
                                            );
                                            if (picked != null) {
                                              setState(() {
                                                _endDate = picked;
                                                _selectedPreset = null;
                                              });
                                            }
                                          },
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 10,
                                            ),
                                            decoration: BoxDecoration(
                                              border: Border.all(
                                                color: const Color(0xFFDCE8E2),
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.event_outlined,
                                                  size: 16,
                                                  color: rrGreen,
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      const Text(
                                                        'To Date',
                                                        style: TextStyle(
                                                          fontSize: 10,
                                                          color: rrMuted,
                                                        ),
                                                      ),
                                                      Text(
                                                        _formatDisplayDate(
                                                          _endDate,
                                                        ),
                                                        style: const TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Divider(height: 24),

                                  // 3. Shop Filter
                                  const Text(
                                    '3. STORE / HUB BRANCH',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: rrGreen,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: const Color(0xFFDCE8E2),
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: DropdownButtonHideUnderline(
                                      child: DropdownButton<String>(
                                        isExpanded: true,
                                        value: _selectedShop,
                                        items:
                                            [
                                                  'All Shops',
                                                  shopData['name'] as String? ?? 'RefillRonda Station (Matina)',
                                                ]
                                                .map(
                                                  (s) => DropdownMenuItem(
                                                    value: s,
                                                    child: Text(s),
                                                  ),
                                                )
                                                .toList(),
                                        onChanged: (v) {
                                          if (v != null) {
                                            setState(() => _selectedShop = v);
                                          }
                                        },
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 18),

                                  // 4. Action Buttons (Preview & Generate/Print)
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 12,
                                            ),
                                            side: const BorderSide(
                                              color: rrGreen,
                                              width: 1.5,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                          icon: const Icon(
                                            Icons.visibility_outlined,
                                            size: 18,
                                            color: rrGreen,
                                          ),
                                          label: const Text(
                                            'Preview PDF',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: rrGreen,
                                            ),
                                          ),
                                          onPressed: () {
                                            ReportPdfService.previewReport(
                                              context: context,
                                              reportType: _selectedType,
                                              startDate: _startDate,
                                              endDate: _endDate,
                                              selectedShop: _selectedShop,
                                              shopData: shopData,
                                              orders: allOrders,
                                              productsDocs: prodDocs,
                                              customersDocs: custDocs,
                                              containersDocs: contDocs,
                                            );
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: FilledButton.icon(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: rrGreen,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 12,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                          icon: _isGenerating
                                              ? const SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        color: Colors.white,
                                                      ),
                                                )
                                              : const Icon(
                                                  Icons.print_outlined,
                                                  size: 18,
                                                ),
                                          label: Text(
                                            _isGenerating
                                                ? 'Generating…'
                                                : 'Print / Save PDF',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          onPressed: _isGenerating
                                              ? null
                                              : () async {
                                                  setState(
                                                    () => _isGenerating = true,
                                                  );
                                                  try {
                                                    await ReportPdfService.printReport(
                                                      reportType: _selectedType,
                                                      startDate: _startDate,
                                                      endDate: _endDate,
                                                      selectedShop:
                                                          _selectedShop,
                                                      shopData: shopData,
                                                      orders: allOrders,
                                                      productsDocs: prodDocs,
                                                      customersDocs: custDocs,
                                                      containersDocs: contDocs,
                                                    );
                                                  } catch (_) {
                                                    if (context.mounted) {
                                                      ScaffoldMessenger.of(
                                                        context,
                                                      ).showSnackBar(
                                                        SnackBar(
                                                          backgroundColor:
                                                              rrAlertRed,
                                                          content: Text(
                                                            'Error generating report. Please try again.',
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                  } finally {
                                                    if (mounted) {
                                                      setState(
                                                        () => _isGenerating =
                                                            false,
                                                      );
                                                    }
                                                  }
                                                },
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),

                          // ── Real-Time Performance Analytics Dashboard ──
                          const Text(
                            'Live Store Analytics',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: rrInk,
                            ),
                          ),
                          const SizedBox(height: 12),

                          LayoutBuilder(
                            builder: (context, size) {
                              final width = (size.maxWidth - 10) / 2;
                              return Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  for (final metric in [
                                    (
                                      'Total orders',
                                      '$totalOrders',
                                      Icons.receipt_long_outlined,
                                      rrAlertBlue,
                                    ),
                                    (
                                      'Completed sales',
                                      '₱${revenue.toStringAsFixed(0)}',
                                      Icons.payments_outlined,
                                      rrDeepGreen,
                                    ),
                                    (
                                      'Average order',
                                      '₱${avgOrder.toStringAsFixed(0)}',
                                      Icons.trending_up_rounded,
                                      rrAlertAmber,
                                    ),
                                    (
                                      'Customers',
                                      '$customerCount',
                                      Icons.people_outline,
                                      const Color(0xFF68458B),
                                    ),
                                  ])
                                    SizedBox(
                                      width: width,
                                      child: _metric(
                                        metric.$1,
                                        metric.$2,
                                        metric.$3,
                                        metric.$4,
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 20),

                          // ── Orders by Status ──
                          _sectionTitle('Orders by Status', Icons.list_alt),
                          const SizedBox(height: 8),
                          Card(
                            color: Colors.white,
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                children: RefillOrder.allStatuses.map((st) {
                                  final count = statusCounts[st] ?? 0;
                                  final pct = totalOrders > 0
                                      ? count / totalOrders
                                      : 0.0;
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 5,
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 10,
                                          height: 10,
                                          decoration: BoxDecoration(
                                            color: _statusColor(st),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            st,
                                            style: const TextStyle(
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 80,
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                            child: LinearProgressIndicator(
                                              value: pct,
                                              backgroundColor: const Color(
                                                0xFFE7EEEB,
                                              ),
                                              color: _statusColor(st),
                                              minHeight: 6,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        SizedBox(
                                          width: 28,
                                          child: Text(
                                            '$count',
                                            textAlign: TextAlign.end,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),

                          // ── Fulfillment Breakdown ──
                          _sectionTitle(
                            'Fulfillment Breakdown',
                            Icons.local_shipping_outlined,
                          ),
                          const SizedBox(height: 8),
                          Card(
                            color: Colors.white,
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      children: [
                                        Icon(
                                          Icons.store_outlined,
                                          color: rrGreen,
                                          size: 28,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          '$pickupCount',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 20,
                                            color: rrInk,
                                          ),
                                        ),
                                        const Text(
                                          'Pickup',
                                          style: TextStyle(
                                            color: rrMuted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    width: 1,
                                    height: 50,
                                    color: const Color(0xFFE7EEEB),
                                  ),
                                  Expanded(
                                    child: Column(
                                      children: [
                                        Icon(
                                          Icons.local_shipping_outlined,
                                          color: Colors.deepPurple,
                                          size: 28,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          '$deliveryCount',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 20,
                                            color: rrInk,
                                          ),
                                        ),
                                        const Text(
                                          'Delivery',
                                          style: TextStyle(
                                            color: rrMuted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),

                          // ── Top Selling Products ──
                          _sectionTitle(
                            'Top Selling Products',
                            Icons.star_outline,
                          ),
                          const SizedBox(height: 8),
                          if (topProducts.isEmpty)
                            Card(
                              color: Colors.white,
                              child: const Padding(
                                padding: EdgeInsets.all(20),
                                child: Center(
                                  child: Text(
                                    'No product sales data yet.',
                                    style: TextStyle(color: rrMuted),
                                  ),
                                ),
                              ),
                            )
                          else
                            Card(
                              color: Colors.white,
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  children: topProducts
                                      .take(8)
                                      .toList()
                                      .asMap()
                                      .entries
                                      .map((entry) {
                                        final rank = entry.key + 1;
                                        final productName = entry.value.key;
                                        final qty = entry.value.value;
                                        final rev =
                                            productRevenue[productName] ?? 0;
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 5,
                                          ),
                                          child: Row(
                                            children: [
                                              CircleAvatar(
                                                radius: 14,
                                                backgroundColor: rank <= 3
                                                    ? const Color(0xFFFFF4CE)
                                                    : const Color(0xFFF5F5F5),
                                                child: Text(
                                                  '$rank',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: rank <= 3
                                                        ? const Color(0xFF896400)
                                                        : rrMuted,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      productName,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        fontSize: 13,
                                                      ),
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                    Text(
                                                      '$qty sold · ₱${rev.toStringAsFixed(0)}',
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        color: rrMuted,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      })
                                      .toList(),
                                ),
                              ),
                            ),
                          const SizedBox(height: 20),

                          // ── Revenue by Category ──
                          _sectionTitle(
                            'Revenue by Category',
                            Icons.pie_chart_outline,
                          ),
                          const SizedBox(height: 8),
                          if (categorySales.isEmpty)
                            Card(
                              color: Colors.white,
                              child: const Padding(
                                padding: EdgeInsets.all(20),
                                child: Center(
                                  child: Text(
                                    'No category data yet.',
                                    style: TextStyle(color: rrMuted),
                                  ),
                                ),
                              ),
                            )
                          else
                            Card(
                              color: Colors.white,
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  children: () {
                                    final sorted =
                                        categorySales.entries.toList()..sort(
                                          (a, b) => b.value.compareTo(a.value),
                                        );
                                    final totalCatRevenue = sorted.fold<double>(
                                      0,
                                      (s, e) => s + e.value,
                                    );
                                    const catColors = [
                                      rrGreen,
                                      rrDeepGreen,
                                      Color(0xFF469B85),
                                      Color(0xFF8BCABA),
                                      Colors.teal,
                                    ];
                                    return sorted.asMap().entries.map((entry) {
                                      final idx = entry.key;
                                      final cat = entry.value.key;
                                      final val = entry.value.value;
                                      final pct = totalCatRevenue > 0
                                          ? val / totalCatRevenue
                                          : 0.0;
                                      final color =
                                          catColors[idx % catColors.length];
                                      return Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 5,
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 10,
                                              height: 10,
                                              decoration: BoxDecoration(
                                                color: color,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                cat,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                            SizedBox(
                                              width: 80,
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                                child: LinearProgressIndicator(
                                                  value: pct,
                                                  backgroundColor: const Color(
                                                    0xFFE7EEEB,
                                                  ),
                                                  color: color,
                                                  minHeight: 6,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              '₱${val.toStringAsFixed(0)}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }).toList();
                                  }(),
                                ),
                              ),
                            ),
                          const SizedBox(height: 20),

                          // ── Container Return Stats ──
                          _sectionTitle(
                            'Container Returns',
                            Icons.recycling_outlined,
                          ),
                          const SizedBox(height: 8),
                          Card(
                            color: Colors.white,
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: totalContainers == 0
                                  ? const Center(
                                      child: Padding(
                                        padding: EdgeInsets.all(8),
                                        child: Text(
                                          'No container records yet.',
                                          style: TextStyle(color: rrMuted),
                                        ),
                                      ),
                                    )
                                  : Column(
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                children: [
                                                  Text(
                                                    '$totalContainers',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 22,
                                                      color: rrInk,
                                                    ),
                                                  ),
                                                  const Text(
                                                    'Total',
                                                    style: TextStyle(
                                                      color: rrMuted,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Expanded(
                                              child: Column(
                                                children: [
                                                  Text(
                                                    '$returned',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 22,
                                                      color: rrGreen,
                                                    ),
                                                  ),
                                                  const Text(
                                                    'Returned',
                                                    style: TextStyle(
                                                      color: rrMuted,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Expanded(
                                              child: Column(
                                                children: [
                                                  Text(
                                                    '$borrowed',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 22,
                                                      color: rrDeepGreen,
                                                    ),
                                                  ),
                                                  const Text(
                                                    'Borrowed',
                                                    style: TextStyle(
                                                      color: rrMuted,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          child: LinearProgressIndicator(
                                            value: totalContainers > 0
                                                ? returned / totalContainers
                                                : 0,
                                            backgroundColor: rrGreen.withValues(
                                              alpha: 0.2,
                                            ),
                                            color: rrGreen,
                                            minHeight: 10,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          '$returnRate% return rate',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: rrGreen,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                          const SizedBox(height: 30),
                        ],
                      );
                    },
                  );
                },
              );
            },
          );
        },
      );
    },
  );

  Widget _sectionTitle(String title, IconData icon) => Row(
    children: [
      Icon(icon, size: 20, color: rrGreen),
      const SizedBox(width: 8),
      Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 16,
          color: rrInk,
        ),
      ),
    ],
  );
}
