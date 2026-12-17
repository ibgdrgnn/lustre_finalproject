import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/app_colors.dart';
import '../models/refill_order.dart';
import '../services/order_repository.dart';
import 'shopping_widgets.dart';

class OrderCancellation extends StatefulWidget {
  const OrderCancellation({
    super.key,
    required this.order,
    required this.admin,
    required this.data,
  });
  final RefillOrder order;
  final bool admin;
  final Map<String, dynamic> data;
  @override
  State<OrderCancellation> createState() => _OrderCancellationState();
}

class _OrderCancellationState extends State<OrderCancellation> {
  bool _busy = false;

  Future<void> _act({bool refund = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final decision = await showDialog<(bool, String)>(
        context: context,
        builder: (_) => _DecisionDialog(
          refund: refund,
          cashless: widget.order.payment == 'GCash',
          total: widget.order.total,
        ),
      );
      if (decision == null || !mounted) return;
      final ref = widget.order.reference!;
      if (refund) {
        await OrderRepository.resolveRefund(
          ref,
          paid: decision.$1,
          evidence: decision.$2,
        );
      } else {
        await OrderRepository.cancel(ref, decision.$2);
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is StateError ? e.message : 'Could not save this change. Check your connection and try again.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.order.status == 'Placed' && !widget.admin) {
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: _busy ? Colors.black26 : rrAlertRed),
          foregroundColor: rrAlertRed,
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
        onPressed: _busy ? null : () => _act(),
        icon: const Icon(Icons.cancel_outlined),
        label: const Text('Cancel order'),
      );
    }
    final state = widget.data['refundStatus'];
    final reason = widget.data['cancellationReason'];
    final note = widget.data['refundNote'];
    return ReceiptPanel(
      title: 'Cancellation details',
      tone: AlertTone.danger,
      icon: Icons.cancel_outlined,
      children: [
        if (reason is String) Text('Reason: $reason'),
        if (state != null) Text('GCash refund: $state'),
        if (state == 'Pending review')
          Text(
            'The shop will check the payment and return any verified funds through GCash.',
          ),
        if (widget.data['refundAmount'] is num && state == 'Refunded')
          Text('Amount refunded: ${peso(widget.data['refundAmount'])}'),
        if (note is String)
          SelectableText(
            state == 'Refunded'
                ? 'Transfer reference: $note'
                : 'Review note: $note',
          ),
        if (widget.admin && state == 'Pending review')
          FilledButton.icon(
            onPressed: _busy ? null : () => _act(refund: true),
            icon: const Icon(Icons.receipt_long_outlined, size: 18),
            label: const Text('Record refund outcome'),
          ),
      ],
    );
  }
}

Future<String?> askShopCancellationReason(
  BuildContext context,
  RefillOrder order,
) async {
  final decision = await showDialog<(bool, String)>(
    context: context,
    builder: (_) => _DecisionDialog(
      refund: false,
      cashless: order.payment == 'GCash',
      total: order.total,
      shopOrder: order,
    ),
  );
  return decision?.$2;
}

class _DecisionDialog extends StatefulWidget {
  const _DecisionDialog({
    required this.refund,
    required this.cashless,
    required this.total,
    this.shopOrder,
  });
  final RefillOrder? shopOrder;
  final bool refund;
  final bool cashless;
  final double total;
  @override
  State<_DecisionDialog> createState() => _DecisionDialogState();
}

class _DecisionDialogState extends State<_DecisionDialog> {
  String? choice;
  String note = '';
  @override
  Widget build(BuildContext context) {
    final shopOrder = widget.shopOrder;
    final options = shopOrder != null
        ? [
            'Item out of stock',
            'Shop temporarily closed',
            'Schedule unavailable',
            if (shopOrder.method.toLowerCase().contains('deliver'))
              'Outside delivery area',
            'Duplicate order',
            'Other reason',
          ]
        : widget.refund
        ? ['Refund sent', 'No payment received']
        : [
            'I need to change my items',
            'I chose the wrong schedule',
            'I no longer need this order',
            'Other reason',
          ];
    final needsText = widget.refund || choice == 'Other reason';
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      backgroundColor: Colors.white,
      icon: Align(
        alignment: Alignment.centerLeft,
        child: CircleAvatar(
          backgroundColor: widget.refund ? rrMint : AlertTone.danger.surface,
          child: Icon(
            widget.refund
                ? Icons.account_balance_wallet_outlined
                : Icons.receipt_long_outlined,
            color: widget.refund ? rrDeepGreen : rrAlertRed,
          ),
        ),
      ),
      title: Text(
        shopOrder != null
            ? 'Cancel order ${shopOrder.id}?'
            : widget.refund
            ? 'Record GCash refund'
            : 'Cancel this order?',
        textAlign: TextAlign.start,
        style: const TextStyle(
          fontSize: 23,
          fontWeight: FontWeight.w800,
          color: rrInk,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            shopOrder != null
                ? 'The customer will see this reason in Order updates.${widget.cashless ? " The GCash payment will need a refund review." : ""}'
                : widget.refund
                ? 'Verify the original payment first. If received, send ${peso(widget.total)} back to the original payer through GCash before recording the transfer.'
                : widget.cashless
                ? 'Choose a reason. The shop will review your GCash payment for a refund.'
                : 'Choose a reason for cancelling.',
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            isExpanded: true,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.list_alt_rounded),
              filled: true,
              fillColor: rrCanvas,
              labelText: widget.refund ? 'Outcome' : 'Reason',
            ),
            items: options
                .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                .toList(),
            onChanged: (v) => setState(() {
              choice = v;
              note = '';
            }),
          ),
          if (needsText && choice != null)
            TextField(
              key: ValueKey(choice),
              maxLength: 250,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: widget.refund
                    ? (choice == 'Refund sent'
                          ? 'GCash transfer reference'
                          : 'Reason no payment was found')
                    : 'Your reason',
              ),
              onChanged: (v) => setState(() => note = v.trim()),
            ),
        ],
      ),
      actions: [
        TextButton.icon(
          icon: Icon(
            widget.refund
                ? Icons.arrow_back_rounded
                : Icons.shopping_bag_outlined,
            size: 18,
          ),
          onPressed: () => Navigator.pop(context),
          label: Text(widget.refund ? 'Back' : 'Keep order'),
        ),
        OutlinedButton.icon(
          icon: Icon(
            widget.refund ? Icons.check_rounded : Icons.cancel_outlined,
            size: 18,
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: widget.refund ? rrGreen : rrAlertRed,
            side: BorderSide(
              color: choice == null || (needsText && note.isEmpty)
                  ? Colors.black26
                  : widget.refund
                  ? rrGreen
                  : rrAlertRed,
            ),
          ),
          onPressed: choice == null || (needsText && note.isEmpty)
              ? null
              : () => Navigator.pop(context, (
                  choice == 'Refund sent',
                  needsText ? note : choice!,
                )),
          label: Text(widget.refund ? 'Save outcome' : 'Confirm cancellation'),
        ),
      ],
    );
  }
}
