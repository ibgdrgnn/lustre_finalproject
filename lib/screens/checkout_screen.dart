import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../models/cart_line.dart';
import '../models/customer_profile.dart';
import '../models/refill_order.dart';
import '../models/refill_plan.dart';
import '../services/gcash_proof_service.dart';
import '../services/cloudinary_service.dart';
import '../widgets/common_widgets.dart';
import '../widgets/delivery_address_editor.dart';
import '../widgets/gcash_proof.dart';
import '../widgets/shopping_widgets.dart';

enum _ReviewAction { editBag, confirm }

class CheckoutIssue implements Exception {
  const CheckoutIssue(this.message);
  final String message;
}

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({
    super.key,
    required this.lines,
    required this.subtotal,
    required this.deposit,
    required this.onPlaceOrder,
    this.profile = const CustomerProfile(name: ''),
    this.subscription,
    this.rewardPoints = 0,
  });
  final List<CartLine> lines;
  final double subtotal;
  final int deposit;
  final Future<void> Function(RefillOrder, Uint8List?, AddressPreference?)
  onPlaceOrder;
  final CustomerProfile profile;
  final String? subscription;
  final int rewardPoints;
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  String _method = 'Pickup';
  bool _useGCash = false;
  Uint8List? _proof;
  bool _picking = false;
  String _schedule = 'Saturday · 10:00 AM – 12:00 PM';
  bool _placing = false;
  bool _redeemRewards = false;
  late String _address = widget.profile.checkoutAddress;
  late Map<String, String> _details = _address.isEmpty
      ? const {}
      : widget.profile.addressDetails;
  bool? _primaryChoice;
  bool _editedAddress = false;
  bool get _primary =>
      _primaryChoice ??
      (_address != widget.profile.address.trim() ||
          widget.profile.isPrimaryAddress);
  RefillPlan? get _plan => RefillPlan.named(widget.subscription);
  bool get _freeDelivery => _plan?.freeDelivery ?? false;

  @override
  Widget build(BuildContext context) {
    final subscriptionDiscount = _plan?.discount(widget.subtotal) ?? 0.0;
    final remainingAfterSub = (widget.subtotal - subscriptionDiscount).clamp(
      0,
      double.infinity,
    );
    final maxRedeemablePesos = (widget.rewardPoints ~/ 10).toDouble().clamp(
      0.0,
      remainingAfterSub.floorToDouble(),
    );
    final pointsDiscount = _redeemRewards ? maxRedeemablePesos : 0.0;
    final pointsUsed = (pointsDiscount * 10).round();
    final totalDiscount = subscriptionDiscount + pointsDiscount;
    final fee = _method == 'Delivery' && !_freeDelivery
        ? RefillPlan.deliveryFee.toDouble()
        : 0.0;
    final total =
        (widget.subtotal - totalDiscount).clamp(0, double.infinity) +
        widget.deposit +
        fee;
    if (_placing) {
      return const PopScope(
        canPop: false,
        child: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Submitting your order…'),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Checkout',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: AbsorbPointer(
        absorbing: _placing || _picking,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
          children: [
            const _CheckoutHeading(1, 'Pickup or delivery'),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _MethodChoice(
                    label: 'Store pickup',
                    price: 'Free',
                    selected: _method == 'Pickup',
                    icon: Icons.storefront_outlined,
                    onTap: () => setState(() => _method = 'Pickup'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MethodChoice(
                    label: 'Delivery',
                    price: _freeDelivery
                        ? 'Free'
                        : '₱${RefillPlan.deliveryFee}',
                    selected: _method == 'Delivery',
                    icon: Icons.local_shipping_outlined,
                    onTap: () => setState(() => _method = 'Delivery'),
                  ),
                ),
              ],
            ),
            if (_method == 'Delivery') ...[
              const SizedBox(height: 8),
              const Text(
                'Delivery address',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              DeliveryAddressEditor(
                address: _address,
                details: _details,
                onChanged: (address, details) => setState(() {
                  _address = address;
                  _details = details;
                  _editedAddress = true;
                }),
              ),
              if (_address.isEmpty && widget.profile.address.trim().isNotEmpty)
                TextButton.icon(
                  icon: const Icon(Icons.bookmark_outline),
                  label: const Text('Use saved address'),
                  onPressed: () => setState(() {
                    _address = widget.profile.address.trim();
                    _details = widget.profile.addressDetails;
                  }),
                ),
              if (_address.isNotEmpty)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('Set as primary address'),
                  subtitle: Text(
                    widget.profile.address.isNotEmpty &&
                            _address != widget.profile.address.trim()
                        ? 'This replaces your saved address when you order. Primary addresses fill in automatically.'
                        : 'Saved to your profile when you order. Check to use it automatically next time.',
                  ),
                  value: _primary,
                  onChanged: (value) => setState(() => _primaryChoice = value),
                ),
            ],
            const SizedBox(height: 18),
            const Text(
              'Available schedule',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _schedule,
              isExpanded: true,
              style: const TextStyle(
                fontSize: 13,
                color: rrInk,
                fontWeight: FontWeight.w600,
              ),
              decoration: const InputDecoration(
                filled: true,
                fillColor: Colors.white,
                prefixIcon: Icon(Icons.calendar_month_outlined),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'Saturday · 10:00 AM – 12:00 PM',
                  child: Text('Saturday · 10 AM – 12 PM'),
                ),
                DropdownMenuItem(
                  value: 'Saturday · 1:00 PM – 3:00 PM',
                  child: Text('Saturday · 1 PM – 3 PM'),
                ),
                DropdownMenuItem(
                  value: 'Monday · 10:00 AM – 12:00 PM',
                  child: Text('Monday · 10 AM – 12 PM'),
                ),
              ],
              onChanged: (value) =>
                  setState(() => _schedule = value ?? _schedule),
            ),
            const SizedBox(height: 24),
            const _CheckoutHeading(2, 'Payment method'),
            SelectableCard(
              title: 'Cash on ${_method.toLowerCase()}',
              subtitle: 'Pay when you receive your refills',
              trailing: '',
              selected: !_useGCash,
              icon: Icons.payments_outlined,
              onTap: () => setState(() {
                _useGCash = false;
                _proof = null;
              }),
            ),
            SelectableCard(
              title: 'GCash',
              subtitle: 'Upload a payment screenshot',
              trailing: '',
              selected: _useGCash,
              icon: Icons.account_balance_wallet_outlined,
              onTap: () => setState(() => _useGCash = true),
            ),
            if (_useGCash)
              GCashProofField(
                image: _proof,
                picking: _picking,
                onPick: _pickProof,
                onRemove: () => setState(() => _proof = null),
              ),
            if (maxRedeemablePesos >= 1) ...[
              const SizedBox(height: 12),
              Card(
                color: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: _redeemRewards ? rrGreen : const Color(0xFFE7EEEB),
                  ),
                ),
                child: SwitchListTile(
                  value: _redeemRewards,
                  activeThumbColor: rrGreen,
                  onChanged: (value) => setState(() => _redeemRewards = value),
                  secondary: const Icon(Icons.stars_rounded, color: rrGreen),
                  title: const Text(
                    'Redeem Ronda Rewards',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: Text(
                    'Use ${(maxRedeemablePesos * 10).round()} pts for ${peso(maxRedeemablePesos)} off (10 pts = ₱1)',
                    style: const TextStyle(fontSize: 12, color: rrMuted),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            const _CheckoutHeading(3, 'Review your order'),
            ReceiptPanel(
              children: [
                for (final (index, line) in widget.lines.indexed) ...[
                  if (index > 0) const Divider(height: 26),
                  RefillRow(line),
                ],
                const Divider(height: 28),
                PriceRow(
                  label: 'Refills subtotal',
                  value: peso(widget.subtotal),
                ),
                if (subscriptionDiscount > 0)
                  PriceRow(
                    label: '${widget.subscription} discount',
                    value: '-${peso(subscriptionDiscount)}',
                  ),
                if (pointsDiscount > 0)
                  PriceRow(
                    label: 'Ronda Rewards ($pointsUsed pts)',
                    value: '-${peso(pointsDiscount)}',
                  ),
                PriceRow(
                  label: 'Refundable container deposits',
                  value: peso(widget.deposit),
                ),
                PriceRow(
                  label: _method == 'Pickup' ? 'Pickup' : 'Delivery',
                  value: _method == 'Pickup'
                      ? 'Free'
                      : (_freeDelivery ? 'Free (Ronda Family)' : peso(fee)),
                ),
                const Divider(height: 24),
                PriceRow(label: 'Order total', value: peso(total), bold: true),
                if (widget.deposit > 0)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Bottle deposits are refundable when borrowed containers are returned and inspected by shop staff.',
                      style: TextStyle(
                        fontSize: 12,
                        color: rrMuted,
                        height: 1.4,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: ReceiptFooter(
        child: PrimaryButton(
          label: _placing ? 'Placing order…' : 'Place order · ${peso(total)}',
          onPressed: _placing || _picking
              ? () {}
              : () async {
                  if (_placing || _picking) return;
                  if (widget.lines.isEmpty ||
                      widget.lines.any(
                        (line) =>
                            line.quantity < 1 ||
                            !line.unitPrice.isFinite ||
                            line.unitPrice <= 0,
                      ) ||
                      !total.isFinite ||
                      total < 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        backgroundColor: rrAlertRed,
                        content: Text(
                          'Review your bag. Each item needs a valid price and quantity.',
                        ),
                      ),
                    );
                    return;
                  }
                  if (_method == 'Delivery' && _address.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        backgroundColor: rrAlertAmber,
                        content: Text(
                          'Enter your delivery address to continue.',
                        ),
                      ),
                    );
                    return;
                  }
                  if (_useGCash && (_proof == null || _proof!.isEmpty)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        backgroundColor: rrAlertAmber,
                        content: Text(
                          'Upload a GCash screenshot showing the reference number.',
                        ),
                      ),
                    );
                    return;
                  }
                  final action = await showDialog<_ReviewAction>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      insetPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 24,
                      ),
                      backgroundColor: Colors.white,
                      title: const Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: rrMint,
                            child: Icon(
                              Icons.receipt_long_outlined,
                              color: rrDeepGreen,
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Review your order',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 22,
                              ),
                            ),
                          ),
                        ],
                      ),
                      scrollable: true,
                      content: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final line in widget.lines) ...[
                            RefillRow(line),
                            const Divider(height: 20),
                          ],
                          PriceRow(label: _method, value: _schedule),
                          if (_method == 'Delivery')
                            PriceRow(label: 'Address', value: _address),
                          PriceRow(
                            label: 'Payment',
                            value: _useGCash
                                ? 'GCash'
                                : 'Cash on ${_method.toLowerCase()}',
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: rrMint,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: PriceRow(
                              label: 'Order total',
                              value: peso(total),
                              bold: true,
                            ),
                          ),
                          if (_useGCash)
                            const Padding(
                              padding: EdgeInsets.only(top: 12),
                              child: Text(
                                'Confirming uploads your receipt to Cloudinary. Anyone with the link can view it. Keep the amount and reference visible and hide unrelated details.',
                                style: TextStyle(fontSize: 12, color: rrMuted),
                              ),
                            ),
                        ],
                      ),
                      actions: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FilledButton.icon(
                              onPressed: () =>
                                  Navigator.pop(ctx, _ReviewAction.confirm),
                              icon: const Icon(Icons.check_rounded),
                              label: const Text('Confirm order'),
                            ),
                            Wrap(
                              alignment: WrapAlignment.spaceEvenly,
                              children: [
                                TextButton.icon(
                                  onPressed: () =>
                                      Navigator.pop(ctx, _ReviewAction.editBag),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Edit bag'),
                                ),
                                TextButton.icon(
                                  onPressed: () => Navigator.pop(ctx),
                                  icon: const Icon(
                                    Icons.arrow_back_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Back to checkout'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                  if (!context.mounted) return;
                  if (action == _ReviewAction.editBag) {
                    Navigator.pop(context);
                    return;
                  }
                  if (action != _ReviewAction.confirm || _placing) return;
                  setState(() => _placing = true);
                  try {
                    await widget.onPlaceOrder(
                      RefillOrder(
                        id: 'pending',
                        lines: List.of(widget.lines),
                        subtotal: widget.subtotal,
                        discount: totalDiscount,
                        pointsRedeemed: pointsUsed,
                        deposit: widget.deposit,
                        deliveryFee: fee,
                        method: _method,
                        schedule: _schedule,
                        payment: _useGCash
                            ? 'GCash'
                            : 'Cash on ${_method.toLowerCase()}',
                        address: _method == 'Delivery' ? _address.trim() : '',
                      ),
                      _useGCash ? _proof : null,
                      _method == 'Delivery' &&
                              (_editedAddress || _primaryChoice != null)
                          ? (details: _details, primary: _primary)
                          : null,
                    );
                  } catch (error) {
                    if (!context.mounted) return;
                    setState(() => _placing = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: rrAlertRed,
                        content: Text(
                          error is CheckoutIssue
                              ? error.message
                              : error is PhotoUploadFailure
                              ? 'Receipt upload failed. Your order was not placed. Please try again.'
                              : 'Order could not be saved. Please try again.',
                        ),
                      ),
                    );
                  }
                },
        ),
      ),
    );
  }

  Future<void> _pickProof() async {
    if (_picking || _placing) return;
    setState(() => _picking = true);
    try {
      final image = await pickGCashProof();
      if (mounted && image != null) setState(() => _proof = image);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: rrAlertRed,
          content: Text(
            'Could not read that image. Choose a clear JPG or PNG screenshot.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }
}

class _CheckoutHeading extends StatelessWidget {
  const _CheckoutHeading(this.number, this.title);
  final int number;
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: rrDeepGreen,
          child: Text(
            '$number',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -.4,
              color: rrInk,
            ),
          ),
        ),
      ],
    ),
  );
}

class _MethodChoice extends StatelessWidget {
  const _MethodChoice({
    required this.label,
    required this.price,
    required this.selected,
    required this.icon,
    required this.onTap,
  });
  final String label;
  final String price;
  final bool selected;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? rrMint : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected ? rrGreen : const Color(0xFFDDEBE4),
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, color: rrGreen, size: 25),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    size: 19,
                    color: selected ? rrGreen : rrMuted,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: rrInk,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                price,
                style: const TextStyle(
                  color: rrGreen,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
