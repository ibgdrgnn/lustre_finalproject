import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../services/admin_repository.dart';
import '../models/refill_order.dart';
import '../widgets/logout_flow.dart';
import '../widgets/notification_reads.dart';
import '../widgets/common_widgets.dart';
import '../widgets/ronda_ui.dart';
import 'admin_modules_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, this.repository, this.userId});
  final String? userId;
  final AdminRepository? repository;
  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late final _repository = widget.repository ?? AdminRepository();
  late final _shopStream = _repository.watchShop();
  int _section = 0;

  final _orders = ValueNotifier<AsyncSnapshot<int>>(
    const AsyncSnapshot.waiting(),
  );
  final _stock = ValueNotifier<AsyncSnapshot<int>>(
    const AsyncSnapshot.waiting(),
  );
  final _returns = ValueNotifier<AsyncSnapshot<int>>(
    const AsyncSnapshot.waiting(),
  );
  final _subscriptions = <StreamSubscription<int>>[];
  late final _reads = NotificationReads(widget.userId, 'admin');
  late final _alerts = Listenable.merge([_orders, _stock, _returns, _reads]);

  final _details = <String, Map<String, String>>{};

  int _track(
    String group,
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final details = <String, String>{};
    for (final doc in docs) {
      final data = doc.data();
      final state = data['status'] ?? data['stockLabel'] ?? data['stock'];
      final version = data['returnRequestedAt'] ?? data['updatedAt'];
      final key = '$group/${doc.id}/$state/$version';
      details[key] = switch (group) {
        'orders' => '${RefillOrder.displayId(doc.id)} · ${state ?? "Placed"}',
        'stock' =>
          '${data["name"] ?? doc.id} · ${data["stockLabel"] ?? data["stock"] ?? "Low stock"}',
        _ =>
          '${data["productName"] ?? "Bottle"} · ${RefillOrder.displayId(data["orderId"] ?? doc.id)}',
      };
    }
    _details[group] = details;
    _reads.update(group, details.keys);
    return details.length;
  }

  @override
  void initState() {
    super.initState();
    _watch(
      _orders,
      _repository.watchOrders().map(
        (docs) => _track(
          'orders',
          docs.where((doc) {
            final status = (doc.data()['status'] ?? 'Placed')
                .toString()
                .trim()
                .toLowerCase();
            return !const {
              'delivered',
              'completed',
              'picked up',
              'cancelled',
              'canceled',
            }.contains(status);
          }),
        ),
      ),
    );
    _watch(
      _stock,
      _repository.watchProducts().map(
        (docs) => _track('stock', docs.where((d) => needsRestock(d.data()))),
      ),
    );
    _watch(
      _returns,
      _repository.watchContainers().map(
        (docs) => _track(
          'returns',
          docs.where((d) => d.data()['status'] == 'Return requested'),
        ),
      ),
    );
  }

  void _watch(ValueNotifier<AsyncSnapshot<int>> count, Stream<int> stream) {
    _subscriptions.add(
      stream.listen(
        (value) {
          count.value = AsyncSnapshot.withData(ConnectionState.active, value);
        },
        onError: (Object error) {
          count.value = AsyncSnapshot.withError(ConnectionState.active, error);
        },
      ),
    );
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _reads.dispose();
    _orders.dispose();
    _stock.dispose();
    _returns.dispose();
    super.dispose();
  }

  void _navigate(int value) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_section != value) setState(() => _section = value);
  }

  Future<void> _notifications() async {
    void openGroup(BuildContext ctx, String group, int target) {
      _reads
          .markRead(group, _details[group]?.keys ?? const <String>[])
          .catchError((Object error) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Could not mark these updates as read.'),
                ),
              );
            }
          });
      Navigator.pop(ctx, target);
    }

    final section = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: ListenableBuilder(
            listenable: _reads,
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Shop notifications',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: rrInk,
                  ),
                ),
                MarkAllReadButton(_reads),
                _Notice(
                  icon: Icons.receipt_long_rounded,
                  title: 'Open orders',
                  counts: _orders,
                  updates:
                      _details['orders']?.entries
                          .where((e) => _reads.isUnread(e.key))
                          .map((e) => e.value)
                          .toList() ??
                      const [],
                  onTap: () => openGroup(ctx, 'orders', 1),
                ),
                _Notice(
                  icon: Icons.inventory_2_rounded,
                  title: 'Low or out of stock',
                  counts: _stock,
                  updates:
                      _details['stock']?.entries
                          .where((e) => _reads.isUnread(e.key))
                          .map((e) => e.value)
                          .toList() ??
                      const [],
                  onTap: () => openGroup(ctx, 'stock', 2),
                  tone: AlertTone.danger,
                ),
                if ((_returns.value.data ?? 0) > 0 || _returns.value.hasError)
                _Notice(
                  icon: Icons.recycling_rounded,
                  title: 'Return requests',
                  tone: AlertTone.warning,
                  counts: _returns,
                  updates:
                      _details['returns']?.entries
                          .where((e) => _reads.isUnread(e.key))
                          .map((e) => e.value)
                          .toList() ??
                      const [],
                  onTap: () => openGroup(ctx, 'returns', 7),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (section != null && mounted) _navigate(section);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: rrCanvas,
    appBar: AppBar(
      automaticallyImplyLeading: false,
      titleSpacing: 16,
      toolbarHeight: 66,
      title: const FittedBox(fit: BoxFit.scaleDown, child: BrandMark()),
      actions: [
        IconButton(
          tooltip: 'Notifications',
          onPressed: _notifications,
          icon: ListenableBuilder(
            listenable: _alerts,
            builder: (context, _) {
              final snapshots = [_orders.value, _stock.value, _returns.value];
              final failed = snapshots.any((s) => s.hasError);
              final count = _reads.unread;
              return Badge(
                isLabelVisible: failed || count > 0,
                backgroundColor: rrAlertRed,
                label: Text(
                  failed
                      ? '!'
                      : count > 99
                      ? '99+'
                      : '$count',
                ),
                child: const Icon(Icons.notifications_none_rounded),
              );
            },
          ),
        ),
        IconButton.filledTonal(
          tooltip: 'Shop settings',
          style: IconButton.styleFrom(
            backgroundColor: rrMint,
            foregroundColor: rrGreen,
          ),
          onPressed: () => _navigate(4),
          icon: StreamBuilder(
            stream: _shopStream,
            builder: (context, snapshot) {
              const fallback = Icon(Icons.storefront_outlined, size: 21);
              final url = snapshot.data?.data()?['logoUrl'];
              if (url is! String || url.isEmpty) return fallback;
              return ClipOval(
                child: Image.network(
                  url,
                  width: 26,
                  height: 26,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => fallback,
                ),
              );
            },
          ),
        ),
        IconButton(
          tooltip: 'Log out',
          onPressed: () => showLogoutFlow(context, admin: true),
          icon: const Icon(Icons.logout_rounded, size: 21),
        ),
        const SizedBox(width: 6),
      ],
    ),
    body: SafeArea(
      top: false,
      bottom: false,
      child: AdminModuleScreen(
        key: ValueKey(_section),
        section: _section,
        repository: _repository,
        onNavigate: _navigate,
      ),
    ),
    bottomNavigationBar: RondaNavBar(
      index: _section >= 3 ? 3 : _section,
      onChanged: _navigate,
      items: const [
        (Icons.dashboard_outlined, Icons.dashboard_rounded, 'Overview'),
        (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Orders'),
        (Icons.inventory_2_outlined, Icons.inventory_2_rounded, 'Products'),
        (Icons.grid_view_outlined, Icons.grid_view_rounded, 'More'),
      ],
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.title,
    required this.icon,
    required this.counts,
    required this.updates,
    required this.onTap,
    this.tone = AlertTone.info,
  });
  final String title;
  final IconData icon;
  final ValueNotifier<AsyncSnapshot<int>> counts;
  final List<String> updates;
  final VoidCallback onTap;
  final AlertTone tone;
  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<AsyncSnapshot<int>>(
        valueListenable: counts,
        builder: (context, snapshot, _) {
          final active = (snapshot.data ?? 0) > 0;
          final color = snapshot.hasError
              ? AlertTone.danger.ink
              : active
              ? tone.ink
              : rrMuted;
          return ListTile(
            contentPadding: EdgeInsets.zero,
            onTap: onTap,
            leading: CircleAvatar(
              backgroundColor: snapshot.hasError
                  ? AlertTone.danger.surface
                  : active
                  ? tone.surface
                  : rrCanvas,
              child: Icon(
                snapshot.hasError || (active && tone == AlertTone.danger)
                    ? Icons.error_outline
                    : icon,
                color: color,
                size: 20,
              ),
            ),
            title: Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            subtitle: snapshot.hasError
                ? const Text('Live updates unavailable')
                : updates.isEmpty
                ? null
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [for (final update in updates) NewUpdate(update)],
                  ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  snapshot.hasError ? '—' : snapshot.data?.toString() ?? '…',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: rrMuted,
                  size: 20,
                ),
              ],
            ),
          );
        },
      );
}
