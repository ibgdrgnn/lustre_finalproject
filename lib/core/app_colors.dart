import 'package:flutter/material.dart';

const Color rrGreen = Color(0xFF0C7768);
const Color rrDeepGreen = Color(0xFF075C52);
const Color rrMint = Color(0xFFE5F5EB);
const Color rrCanvas = Color(0xFFF5F9F6);
const Color rrInk = Color(0xFF182D29);
const Color rrMuted = Color(0xFF597169);

const rrFavoriteRed = Color(0xFFBE2446);
const rrAlertRed = Color(0xFFB4232D);
const rrAlertAmber = Color(0xFF8B4A05);
const rrAlertBlue = Color(0xFF195BA4);

enum OrderGroup {
  pending('Pending', AlertTone.warning),
  inProgress('In progress', AlertTone.info),
  completed('Completed', AlertTone.success),
  cancelled('Cancelled', AlertTone.danger);

  const OrderGroup(this.label, this.tone);
  final String label;
  final AlertTone tone;

  static OrderGroup forStatus(String status) =>
      switch (status.trim().toLowerCase()) {
        'confirmed' ||
        'preparing' ||
        'ready for pickup' ||
        'out for delivery' => inProgress,
        'delivered' || 'completed' || 'picked up' => completed,
        'cancelled' || 'canceled' || 'failed' => cancelled,
        _ => pending,
      };
}

/// Use these pairs only for alerts and status indicators, never navigation.

enum AlertTone {
  info(rrAlertBlue, Color(0xFFE9F3FF)),
  warning(rrAlertAmber, Color(0xFFFFF2D8)),
  danger(rrAlertRed, Color(0xFFFDECEC)),
  success(rrDeepGreen, rrMint);

  const AlertTone(this.ink, this.surface);
  final Color ink;
  final Color surface;

  static AlertTone forOrder(String status) => OrderGroup.forStatus(status).tone;

  static AlertTone forBottle(String status, String due, DateTime now) {
    final state = status.trim().toLowerCase();
    if (state == 'returned') return success;
    final date = DateTime.tryParse(due);
    if (state == 'return requested' ||
        (date != null && !date.isAfter(DateUtils.dateOnly(now)))) {
      return warning;
    }
    return info;
  }
}

const bottleStatusTones = {
  'On loan': AlertTone.info,
  'Requested': AlertTone.warning,
  'Returned': AlertTone.success,
};

String bottleStatusLabel(String? raw) => switch (raw?.trim().toLowerCase()) {
  'returned' => 'Returned',
  'return requested' || 'requested' => 'Requested',
  'borrowed' || 'on loan' || null => 'On loan',
  _ => raw!,
};
