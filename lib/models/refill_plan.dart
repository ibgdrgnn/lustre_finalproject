enum RefillPlan {
  regular('Ronda Regular', 299, 5),
  family('Ronda Family', 499, 10, freeDelivery: true);

  const RefillPlan(
    this.label,
    this.monthlyFee,
    this.percent, {
    this.freeDelivery = false,
  });
  final String label;
  final int monthlyFee;
  final int percent;
  final bool freeDelivery;
  static const deliveryFee = 49;
  static RefillPlan? named(String? name) =>
      values.where((p) => p.label == name).firstOrNull;
  double discount(double subtotal) => subtotal * percent / 100;
  double estimate(double monthlyRefills, int deliveries) =>
      monthlyFee +
      monthlyRefills -
      discount(monthlyRefills) +
      (freeDelivery ? 0 : deliveryFee * deliveries);
}
