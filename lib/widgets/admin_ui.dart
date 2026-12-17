import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/formatters.dart';

const adminRed = rrAlertRed;
const _pale = Color(0xFFC5EDE0);

class ShopHeading extends StatelessWidget {
  const ShopHeading(
    this.title, {
    super.key,
    this.onBack,
    this.action,
    this.eyebrow,
  });
  final String title;
  final VoidCallback? onBack;
  final Widget? action;
  final String? eyebrow;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      children: [
        if (onBack != null) ...[
          IconButton.filledTonal(
            tooltip: 'Back to more tools',
            onPressed: onBack,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: rrGreen,
            ),
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                (eyebrow ?? 'Shop admin').toUpperCase(),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 10,
                  letterSpacing: 1.45,
                  color: rrGreen,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 25,
                  letterSpacing: -0.8,
                  height: 1.13,
                  color: rrInk,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        if (action != null) ...[const SizedBox(width: 8), action!],
      ],
    ),
  );
}

class ShopSales extends StatefulWidget {
  const ShopSales({
    super.key,
    required this.sales,
    required this.paidCount,
    required this.period,
    required this.week,
    required this.onPeriod,
    required this.onReports,
    required this.today,
  });
  final double sales;
  final int paidCount;
  final String period;
  final List<double> week;
  final DateTime today;
  final ValueChanged<String> onPeriod;
  final VoidCallback onReports;
  @override
  State<ShopSales> createState() => _ShopSalesState();
}

class _ShopSalesState extends State<ShopSales> {
  int? _selected;
  @override
  Widget build(BuildContext context) {
    final maxDay = math.max(1.0, widget.week.reduce(math.max));
    final weekly = widget.week.reduce((a, b) => a + b);
    final local = MaterialLocalizations.of(context);
    DateTime day(int i) => DateTime(
      widget.today.year,
      widget.today.month,
      widget.today.day - 6 + i,
    );
    final selected = _selected;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [rrDeepGreen, rrGreen],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: Color(0x20075C52),
            blurRadius: 22,
            offset: Offset(0, 9),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Total sales',
                    style: TextStyle(
                      color: _pale,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Select sales period',
                  initialValue: widget.period,
                  onSelected: widget.onPeriod,
                  itemBuilder: (_) => [
                    for (final period in [
                      'Today',
                      'This Week',
                      'This Month',
                      'All Time',
                    ])
                      CheckedPopupMenuItem<String>(
                        value: period,
                        checked: period == widget.period,
                        child: Text(period),
                      ),
                  ],
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 7, 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .13),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.period,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.expand_more_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Semantics(
              button: true,
              label: 'Open sales reports',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onReports,
                child: Row(
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          peso(widget.sales),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 34,
                            letterSpacing: -1.2,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.north_east_rounded,
                      size: 18,
                      color: _pale,
                    ),
                  ],
                ),
              ),
            ),
            Text(
              '${widget.paidCount} paid or completed ${widget.paidCount == 1 ? 'order' : 'orders'}',
              style: const TextStyle(fontSize: 12, color: _pale),
            ),
            const Divider(height: 26, color: Color(0x33FFFFFF)),
            Row(
              children: [
                Expanded(
                  child: Text(
                    selected == null
                        ? 'Last 7 days'
                        : local.formatMediumDate(day(selected)),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
                Expanded(
                  child: FittedBox(
                    alignment: Alignment.centerRight,
                    fit: BoxFit.scaleDown,
                    child: Text(
                      peso(selected == null ? weekly : widget.week[selected]),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Semantics(
                      label:
                          '${local.formatMediumDate(day(i))}, ${peso(widget.week[i])}',
                      selected: selected == i,
                      button: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(
                          () => _selected = selected == i ? null : i,
                        ),
                        child: Column(
                          children: [
                            Container(
                              height: 48,
                              width: 18,
                              alignment: Alignment.bottomCenter,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .11),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeOutCubic,
                                height: widget.week[i] == 0
                                    ? 0
                                    : math.max(
                                        3.0,
                                        48 * widget.week[i] / maxDay,
                                      ),
                                decoration: BoxDecoration(
                                  color:
                                      selected == i ||
                                          (selected == null && i == 6)
                                      ? Colors.white
                                      : const Color(0xFF91E4C9),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            FittedBox(
                              child: Text(
                                const [
                                  'Mon',
                                  'Tue',
                                  'Wed',
                                  'Thu',
                                  'Fri',
                                  'Sat',
                                  'Sun',
                                ][day(i).weekday - 1],
                                style: TextStyle(
                                  fontSize: 11,
                                  color:
                                      selected == i ||
                                          (selected == null && i == 6)
                                      ? Colors.white
                                      : _pale,
                                  fontWeight:
                                      selected == i ||
                                          (selected == null && i == 6)
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ShopCounts extends StatelessWidget {
  const ShopCounts(this.entries, {super.key, this.entryColors = const {}});
  final Map<String, Color> entryColors;
  final List<(IconData, String, int, VoidCallback?)> entries;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: Color(0xFFE2ECE6)),
    ),
    clipBehavior: Clip.antiAlias,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in entries)
          Expanded(
            child: InkWell(
              onTap: entry.$4,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 14,
                ),
                child: Column(
                  children: [
                    Icon(entry.$1, color: entryColors[entry.$2] ?? rrGreen, size: 21),
                    const SizedBox(height: 4),
                    Text(
                      '${entry.$3}',
                      style: TextStyle(
                        color: entryColors[entry.$2] ?? rrInk,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      entry.$2,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: entryColors[entry.$2] ?? rrMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class ShopAlert extends StatelessWidget {
  const ShopAlert(
    this.label,
    this.icon,
    this.onTap, {
    super.key,
    this.tone = AlertTone.info,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final AlertTone tone;

  @override
  Widget build(BuildContext context) {
    final color = tone.ink;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(15),
        color: tone.surface,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
            child: Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: color, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ShopFilters extends StatelessWidget {
  const ShopFilters({
    super.key,
    this.iconFor,
    this.tones = const {},
    required this.counts,
    required this.selected,
    required this.onSelected,
  });
  final Map<String, AlertTone> tones;
  final IconData Function(String)? iconFor;
  final Map<String, int> counts;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final entry in counts.entries)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              avatar: Icon(iconFor?.call(entry.key) ?? switch (entry.key) {
                'All' => Icons.apps_rounded,
                'Pending' => Icons.schedule_rounded,
                'In progress' => Icons.pending_actions_rounded,
                'Completed' || 'Returned' => Icons.task_alt_rounded,
                'Cancelled' => Icons.cancel_outlined,
                'On loan' => Icons.outbox_outlined,
                'Requested' => Icons.assignment_return_outlined,
                _ => Icons.category_outlined,
              }, size: 16, color: entry.key == selected ? Colors.white : tones[entry.key]?.ink ?? rrDeepGreen),
              label: Text('${entry.key}  ${entry.value}'),
              labelStyle: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: entry.key == selected ? Colors.white : tones[entry.key]?.ink ?? rrDeepGreen,
              ),
              showCheckmark: false,
              backgroundColor: tones[entry.key]?.surface ?? Colors.white,
              selectedColor: tones[entry.key]?.ink ?? rrGreen,
              shape: const StadiumBorder(),
              side: BorderSide(
                color: entry.key == selected
                    ? tones[entry.key]?.ink ?? rrGreen
                    : const Color(0xFFD8E7E1),
              ),
              selected: entry.key == selected,
              onSelected: (_) => onSelected(entry.key),
            ),
          ),
      ],
    ),
  );
}
