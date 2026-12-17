import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../models/bottle_record.dart';
import '../models/refill_order.dart';
import '../widgets/bottle_qr_pass.dart';
import '../widgets/common_widgets.dart';
import '../widgets/ronda_ui.dart';

class RondaScreen extends StatelessWidget {
  const RondaScreen({
    super.key,
    required this.orders,
    required this.bottles,
    required this.rewardPoints,
  });
  final List<RefillOrder> orders;
  final List<BottleRecord> bottles;
  final int rewardPoints;

  static double _litersForSize(String size) {
    final s = size.toLowerCase().trim();
    if (s.startsWith('500')) return 0.5;
    if (s.startsWith('2')) return 2.0;
    return 1.0;
  }

  @override
  Widget build(BuildContext context) {
    final activeBottles = bottles
        .where((bottle) => bottle.status.trim().toLowerCase() != 'returned')
        .toList();
    final returnedBottles = bottles
        .where((bottle) => bottle.status.trim().toLowerCase() == 'returned')
        .toList();
    final refundedTotal = returnedBottles.fold<int>(
      0,
      (sum, bottle) => sum + bottle.deposit,
    );
    final bottleCount = activeBottles.length;
    final completedOrders = orders
        .where((o) => o.status.toLowerCase() != 'cancelled')
        .toList();
    var refillCount = 0;
    var totalLiters = 0.0;
    for (final order in completedOrders) {
      for (final line in order.lines) {
        refillCount += line.quantity;
        totalLiters += _litersForSize(line.size) * line.quantity;
      }
    }
    final redeemablePesos = (rewardPoints ~/ 10).toDouble();
    final now = DateTime.now();
    return CustomScrollView(
      slivers: [
        const SliverAppBar(pinned: true, title: Text('My Ronda')),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              RondaHero(
                eyebrow: 'RONDA REWARDS',
                title: '$rewardPoints pts',
                subtitle: redeemablePesos >= 1
                    ? '${peso(redeemablePesos)} available at checkout'
                    : 'Earn 1 point per ₱1 of refills.',
                artwork: const _RewardsSeal(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: List.generate(
                        10,
                        (i) => Expanded(
                          child: Container(
                            height: 7,
                            margin: EdgeInsets.only(right: i == 9 ? 0 : 4),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              color: i < rewardPoints % 10
                                  ? rrMint
                                  : Colors.white.withValues(alpha: .23),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      rewardPoints % 10 == 0
                          ? 'Every 10 points takes ₱1 off a refill.'
                          : '${10 - rewardPoints % 10} more ${rewardPoints % 10 == 9 ? "point" : "points"} for another ₱1 off',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 18,
                  horizontal: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFE0EBE6)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _ImpactStatCard(
                        value: '$refillCount',
                        label: 'Refills',
                        iconColor: const Color(0xFF226BB0),
                        icon: Icons.water_drop_outlined,
                      ),
                    ),
                    Expanded(
                      child: _ImpactStatCard(
                        value: '${totalLiters.toStringAsFixed(1)} L',
                        label: 'Volume',
                        iconColor: const Color(0xFF7654B0),
                        icon: Icons.opacity_rounded,
                      ),
                    ),
                    Expanded(
                      child: _ImpactStatCard(
                        value: '${returnedBottles.length}',
                        label: 'Returned',
                        iconColor: const Color(0xFF237A43),
                        icon: Icons.recycling_rounded,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 23),
              const RondaSectionTitle('Borrowed containers'),
              if (bottleCount == 0)
                const InfoCard(
                  icon: Icons.water_drop_outlined,
                  title: 'No borrowed bottles yet',
                  message: 'Choose “Borrow a reusable bottle” when adding a refill to see the deposit and return details here.',
                ),
              ...activeBottles.map(
                (bottle) => Card(
                  color: Colors.white,
                  elevation: 0,
                  margin: const EdgeInsets.only(top: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: Color(0xFFE7EEEB)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const CircleAvatar(
                              backgroundColor: rrMint,
                              child: Icon(
                                Icons.local_drink_outlined,
                                color: rrGreen,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${bottle.productName} · ${bottle.size}',
                                    style: const TextStyle(
                                      color: rrInk,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${bottleStatusLabel(bottle.status)} · ${bottle.shortCode}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: (bottleStatusTones[bottleStatusLabel(bottle.status)] ?? AlertTone.info).ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 26),
                        Wrap(
                          spacing: 18,
                          runSpacing: 6,
                          children: [
                            _BottleDetail('Return by', bottle.returnDue, color: AlertTone.forBottle(bottle.status, bottle.returnDue, now) == AlertTone.warning ? rrAlertAmber : rrInk),
                            _BottleDetail('Deposit', '₱${bottle.deposit}'),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: rrGreen,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                            ),
                            onPressed: () => showBottleQrPass(context, bottle),
                            icon: const Icon(Icons.qr_code_2, size: 16),
                            label: const Text('Show return QR'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (returnedBottles.isNotEmpty) ...[
                const SizedBox(height: 18),
                const RondaSectionTitle('Returned bottles'),
                ...returnedBottles.map(
                  (bottle) => InfoCard(
                    icon: Icons.check_circle_outline,
                    tone: AlertTone.success,
                    title: 'Returned · ${bottle.productName} · ${bottle.size}',
                    message: '₱${bottle.deposit} deposit refunded',
                  ),
                ),
              ],
              const SizedBox(height: 18),
              const RondaSectionTitle('Refill activity'),
              const SizedBox(height: 10),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE0EBE6)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Column(
                    children: [
                      PriceRow(
                        label: 'Orders placed',
                        value: '${orders.length}',
                      ),
                      PriceRow(label: 'Bottles on loan', value: '$bottleCount'),
                      PriceRow(
                        label: 'Bottles returned',
                        value: '${returnedBottles.length}',
                      ),
                      const Divider(height: 18),
                      PriceRow(
                        label: 'Deposits refunded',
                        value: peso(refundedTotal),
                        bold: true,
                      ),
                    ],
                  ),
                ),
              ),
            ]),
          ),
        ),
      ],
    );
  }
}

class _ImpactStatCard extends StatelessWidget {
  const _ImpactStatCard({
    required this.value,
    required this.label,
    required this.icon,
    required this.iconColor,
  });
  final String value;
  final String label;
  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Icon(icon, color: iconColor, size: 22),
      const SizedBox(height: 7),
      Text(
        value,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 18,
          color: rrInk,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: Color(0xFF536C62)),
      ),
    ],
  );
}

class _BottleDetail extends StatelessWidget {
  const _BottleDetail(this.label, this.value, {this.color = rrInk});
  final Color color;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(fontSize: 12, color: Color(0xFF536C62)),
      ),
      Text(
        value,
        style: TextStyle(fontWeight: FontWeight.w700, color: color),
      ),
    ],
  );
}

class _RewardsSeal extends StatelessWidget {
  const _RewardsSeal();
  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: -.18,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Icon(
          Icons.brightness_5_rounded,
          color: Colors.white.withValues(alpha: .22),
          size: 74,
        ),
        const Icon(Icons.brightness_5_rounded, color: rrMint, size: 62),
        const Icon(Icons.eco_rounded, color: rrGreen, size: 26),
      ],
    ),
  );
}
