import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/refill_plan.dart';
import '../widgets/ronda_ui.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({
    super.key,
    required this.activePlan,
    required this.onChoose,
    this.onCancel,
    this.bagSubtotal = 0,
  });
  final String? activePlan;
  final Future<void> Function(String) onChoose;
  final Future<void> Function()? onCancel;
  final double bagSubtotal;
  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  late RefillPlan? _selected = RefillPlan.named(widget.activePlan);
  bool _busy = false;
  String? _error;

  Future<void> _confirm(RefillPlan? plan) async {
    if (_busy || plan?.label == widget.activePlan) return;
    final cancel = plan == null;
    final switching = widget.activePlan != null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(
          cancel
              ? 'Cancel your plan?'
              : switching
              ? 'Switch plans?'
              : 'Confirm your plan',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (switching)
              Text(
                'Current plan · ${widget.activePlan}',
                style: const TextStyle(color: rrMuted),
              ),
            const SizedBox(height: 10),
            if (plan != null) ...[
              Text(
                plan.label,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              Text(
                '₱${plan.monthlyFee} per month · ${plan.percent}% off refills',
              ),
              Text(
                plan.freeDelivery
                    ? 'Delivery included'
                    : '₱${RefillPlan.deliveryFee} per delivery',
              ),
              const SizedBox(height: 10),
              const Text(
                'Benefits apply to new orders immediately. This app saves your selection without charging you or setting up automatic payments.',
              ),
            ] else
              const Text(
                'New orders will use standard refill prices and delivery fees. Existing orders stay the same.',
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(cancel ? 'Keep plan' : 'Go back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(cancel ? 'Confirm cancellation' : 'Confirm plan'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (plan == null) {
        await widget.onCancel!();
      } else {
        await widget.onChoose(plan.label);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: rrDeepGreen,
          content: Text(
            cancel ? 'Subscription cancelled.' : '${plan.label} is now active.',
          ),
        ),
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted)
        setState(() {
          _busy = false;
          _error =
              'Could not save the change. Check your connection and try again.';
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final unchanged = selected?.label == widget.activePlan;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Refill subscription')),
        body: AbsorbPointer(
          absorbing: _busy,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
            children: [
              RondaHero(
                eyebrow: widget.activePlan == null
                    ? 'Monthly plans'
                    : 'Current plan',
                title: widget.activePlan ?? 'Save on refills',
                subtitle: widget.activePlan == null
                    ? 'You can also order without a plan.'
                    : 'Switch or cancel for future orders at any time.',
                artwork: const Icon(
                  Icons.event_repeat_rounded,
                  color: rrMint,
                  size: 46,
                ),
              ),
              if (widget.activePlan != null && widget.onCancel != null)
                TextButton(
                  onPressed: () => _confirm(null),
                  style: TextButton.styleFrom(foregroundColor: rrAlertRed),
                  child: const Text('Cancel current plan'),
                ),
              const SizedBox(height: 14),
              const RondaSectionTitle('Compare plans'),
              const SizedBox(height: 12),
              for (final plan in RefillPlan.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: PlanCard(
                    plan: plan,
                    active: plan.label == widget.activePlan,
                    selected: selected == plan,
                    onTap: () => setState(() {
                      _selected = plan;
                      _error = null;
                    }),
                  ),
                ),
            ],
          ),
        ),
        bottomNavigationBar: Material(
          color: Colors.white,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: rrAlertRed),
                      ),
                    ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: unchanged || _busy || selected == null
                        ? null
                        : () => _confirm(selected),
                    child: Text(
                      _busy
                          ? 'Saving…'
                          : selected == null
                          ? 'Select a plan'
                          : unchanged
                          ? 'Current plan'
                          : 'Review ${selected.label}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PlanCard extends StatelessWidget {
  const PlanCard({
    super.key,
    required this.plan,
    required this.selected,
    required this.active,
    required this.onTap,
  });
  final RefillPlan plan;
  final bool selected, active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final card = _card();
    if (plan != RefillPlan.family ||
        selected ||
        active ||
        MediaQuery.disableAnimationsOf(context)) {
      return card;
    }
    // Two gentle sweeps, then leave the gold outline at rest.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 2.0),
      duration: const Duration(seconds: 6),
      child: card,
      builder: (context, value, child) {
        final x = (value % 1) * 3.6 - 1.8;
        return DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(21),
            gradient: LinearGradient(
              begin: Alignment(x - .55, -.3),
              end: Alignment(x + .55, .3),
              colors: const [
                Color(0x00FFCA52),
                Color(0x38FFCA52),
                Color(0x00FFCA52),
              ],
            ),
          ),
          child: child,
        );
      },
    );
  }

  Widget _card() => Semantics(
    selected: selected,
    button: true,
    child: Material(
      color: plan == RefillPlan.family
          ? const Color(0xFFFFFAED)
          : selected
          ? const Color(0xFFF0FBF5)
          : Colors.white,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: selected
              ? rrGreen
              : plan == RefillPlan.family
              ? const Color(0xFFE8BE62)
              : const Color(0xFFDBEAE3),
          width: selected ? 1.8 : 1,
        ),
        borderRadius: BorderRadius.circular(21),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      plan.label,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (active)
                    const Text(
                      'Current',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: rrGreen,
                        fontSize: 12,
                      ),
                    ),
                  const SizedBox(width: 8),
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: selected ? rrGreen : rrMuted,
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                '₱${plan.monthlyFee} / month',
                style: const TextStyle(
                  color: rrDeepGreen,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              const Divider(height: 22),
              for (final text in [
                '${plan.percent}% off refills',
                plan.freeDelivery
                    ? 'Free delivery'
                    : '₱${RefillPlan.deliveryFee} per delivery',
                plan.freeDelivery
                    ? 'Larger monthly refill bundle'
                    : 'Monthly bundle and priority slots',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        color: rrGreen,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(text, style: const TextStyle(fontSize: 13)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
