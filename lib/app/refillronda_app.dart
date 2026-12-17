import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../widgets/ronda_ui.dart';
import '../widgets/notification_reads.dart';
import '../widgets/customer_order_update.dart';
import '../models/cart_line.dart';
import '../models/bottle_record.dart';
import '../models/product.dart';
import '../models/refill_order.dart';
import '../screens/account_screen.dart';
import '../screens/cart_screen.dart';
import '../screens/catalog_screen.dart';
import '../screens/checkout_screen.dart';
import '../screens/home_screen.dart';
import '../screens/order_confirmation_screen.dart';
import '../screens/order_details_screen.dart';
import '../screens/orders_screen.dart';
import '../screens/product_sheet.dart';
import '../screens/ronda_screen.dart';
import '../screens/subscription_screen.dart';
import '../services/order_repository.dart';
import '../services/product_repository.dart';
import '../services/subscription_repository.dart';
import '../models/customer_profile.dart';
import '../services/customer_repository.dart';

class RefillRondaApp extends StatefulWidget {
  const RefillRondaApp({super.key, required this.customerId});
  final String customerId;

  @override
  State<RefillRondaApp> createState() => _RefillRondaAppState();
}

class _RefillRondaAppState extends State<RefillRondaApp> {
  int _tab = 0;
  String _catalogCategory = 'All';
  int _catalogVisit = 0;
  final Map<String, CartLine> _cart = {};
  final ValueNotifier<int> _cartRevision = ValueNotifier(0);
  List<RefillOrder> _orders = [];
  List<BottleRecord> _bottles = [];
  int _rewardPoints = 0;
  Set<String> _favorites = {};
  List<Product> _catalogProducts = [];
  String? _subscription;
  late final String _customerId;
  late final NotificationReads _reads;
  late final StreamSubscription<List<Product>> _productsSubscription;
  late final StreamSubscription<List<RefillOrder>> _ordersSubscription;
  late final StreamSubscription<List<BottleRecord>> _bottlesSubscription;
  Map<String, dynamic>? _profile;
  late final StreamSubscription<Map<String, dynamic>> _profileSubscription;
  late final StreamSubscription<Set<String>> _favoritesSubscription;
  late final StreamSubscription<String?> _subscriptionSubscription;
  final _productRepository = ProductRepository();
  final _orderRepository = OrderRepository();
  final _subscriptionRepository = SubscriptionRepository();
  final _customerRepository = CustomerRepository();

  double get _subtotal => _cart.values.fold(0, (sum, line) => sum + line.total);
  int get _depositTotal => _cart.values.fold(
    0,
    (sum, line) => sum + (line.borrowBottle ? 50 * line.quantity : 0),
  );

  @override
  void initState() {
    super.initState();
    _customerId = widget.customerId;
    _reads = NotificationReads(_customerId, 'customer')
      ..addListener(_refreshNotifications);
    _productsSubscription = _productRepository.watchProducts().listen(
      (items) {
        if (mounted) setState(() => _catalogProducts = items);
      },
      onError: (Object e) => _warn(
        'Could not refresh products. Check your connection and reopen the app.',
      ),
    );
    _ordersSubscription = _orderRepository.watchOrders(_customerId).listen(
      (orders) {
        if (!mounted) return;
        _orders = orders;
        _reads.update(
          NotificationReads.customerOrderReads,
          _orderUpdates.map((o) => o.updateKey),
        );
      },
      onError: (Object e) => _warn(
        'Could not refresh orders. Check your connection and reopen the app.',
      ),
    );
    _bottlesSubscription = _orderRepository
        .watchBottleRecords(_customerId)
        .listen(
          (bottles) {
            if (mounted) setState(() => _bottles = bottles);
          },
          onError: (Object e) => _warn(
            'Could not refresh bottle records. Check your connection and reopen the app.',
          ),
        );
    _profileSubscription = _customerRepository
        .watchProfile(_customerId)
        .listen(
          (data) {
            if (mounted)
              setState(() {
                _profile = data;
                _rewardPoints = (data['rewardPoints'] as num? ?? 0).toInt();
              });
          },
          onError: (Object error) {
            _warn(
              'Could not refresh your profile. Check your connection and reopen the app.',
            );
          },
        );
    _favoritesSubscription = _customerRepository
        .watchFavorites(_customerId)
        .listen(
          (favorites) {
            if (mounted) setState(() => _favorites = favorites);
          },
          onError: (Object e) => _warn(
            'Could not refresh favorites. Check your connection and reopen the app.',
          ),
        );
    _subscriptionSubscription = _subscriptionRepository
        .watchPlan(_customerId)
        .listen(
          (plan) {
            if (mounted) setState(() => _subscription = plan);
          },
          onError: (Object e) => _warn(
            'Could not refresh your subscription. Check your connection and reopen the app.',
          ),
        );
  }

  @override
  void dispose() {
    _reads.dispose();
    _productsSubscription.cancel();
    _ordersSubscription.cancel();
    _bottlesSubscription.cancel();
    _profileSubscription.cancel();
    _favoritesSubscription.cancel();
    _subscriptionSubscription.cancel();
    _cartRevision.dispose();
    super.dispose();
  }

  void _addToCart(
    Product product,
    String scent,
    String size,
    double price,
    bool borrow,
    int quantity,
  ) {
    final key = '${product.id}-$scent-$size-${borrow ? 'borrow' : 'own'}';
    setState(() {
      final existing = _cart[key];
      if (existing == null) {
        _cart[key] = CartLine(
          key: key,
          product: product,
          scent: scent,
          size: size,
          unitPrice: price,
          borrowBottle: borrow,
          quantity: quantity,
        );
      } else {
        existing.quantity += quantity;
      }
      _cartRevision.value++;
    });
  }

  void _changeQuantity(CartLine line, int delta) {
    setState(() {
      line.quantity += delta;
      if (line.quantity <= 0) _cart.remove(line.key);
      _cartRevision.value++;
    });
  }

  void _refreshNotifications() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final activeUpdates = _orders.where((o) => o.isActiveUpdate).toList();
    final profile = CustomerProfile.fromMap(
      _profile ?? {},
      fallbackName: FirebaseAuth.instance.currentUser?.displayName ?? '',
    );
    final pages = <Widget>[
      HomeScreen(
        onBrowse: () => _browse('All'),
        displayName: profile.preferredName.isEmpty
            ? profile.name.trim().split(RegExp(r'\s+')).first
            : profile.preferredName,
        rewardPoints: _rewardPoints,
        onRonda: () => setState(() => _tab = 3),
        onCart: _openCart,
        onProduct: _showProduct,
        cartCount: _cart.values.fold(0, (sum, line) => sum + line.quantity),
        subscription: _subscription,
        onSubscribe: _showSubscription,
        productList: _catalogProducts,
        onCategoryTap: _browse,
        favoriteIds: _favorites,
        onToggleFavorite: _toggleFavorite,
        activeOrderUpdates: activeUpdates,
        unreadCount: _reads.unread,
        onNotificationsTap: _openNotifications,
      ),
      CatalogScreen(
        key: ValueKey(_catalogVisit),
        onProduct: _showProduct,
        onCart: _openCart,
        cartCount: _cart.values.fold(0, (sum, line) => sum + line.quantity),
        productList: _catalogProducts,
        selectedCategory: _catalogCategory,
        onCategoryChanged: (category) =>
            setState(() => _catalogCategory = category),
        favoriteIds: _favorites,
        onToggleFavorite: _toggleFavorite,
      ),
      OrdersScreen(orders: _orders, onReorder: _reorder),
      RondaScreen(
        orders: _orders,
        bottles: _bottles,
        rewardPoints: _rewardPoints,
      ),
      AccountScreen(
        profileData: _profile,
        onOrders: () => setState(() => _tab = 2),
        onRonda: () => setState(() => _tab = 3),
        onPlans: _showSubscription,
        activePlan: _subscription,
      ),
    ];
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _tab, children: pages),
      ),
      bottomNavigationBar: RondaNavBar(
        index: _tab,
        onChanged: (index) => setState(() => _tab = index),
        items: customerNavItems,
      ),
    );
  }

  void _browse(String category) {
    setState(() {
      _catalogVisit++;
      _catalogCategory = category;
      _tab = 1;
    });
  }

  void _openCart() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ValueListenableBuilder<int>(
          valueListenable: _cartRevision,
          builder: (context, revision, child) => CartScreen(
            lines: _cart.values.toList(),
            subtotal: _subtotal,
            deposit: _depositTotal,
            onQuantity: _changeQuantity,
            onCheckout: _checkout,
            onBrowse: () {
              Navigator.of(context).pop();
              _browse('All');
            },
          ),
        ),
      ),
    );
  }

  void _warn(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(backgroundColor: rrAlertRed, content: Text(message)),
      );
  }

  Future<void> _toggleFavorite(Product product) async {
    try {
      await _customerRepository.toggleFavorite(
        _customerId,
        product.id,
        _favorites.contains(product.id),
      );
    } catch (_) {
      _warn("Could not update favorites. Please try again.");
    }
  }

  void _reorder(RefillOrder order) {
    for (final line in order.lines) {
      _addToCart(
        line.product,
        line.scent,
        line.size,
        line.unitPrice,
        line.borrowBottle,
        line.quantity,
      );
    }
    _openCart();
  }

  Iterable<RefillOrder> get _orderUpdates =>
      _orders.where((o) => o.hasCustomerUpdate);

  void _openNotifications() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListenableBuilder(
          listenable: _reads,
          builder: (context, _) {
            final updates = _orderUpdates.toList();
            final unread = updates.where((o) => _reads.isUnread(o.updateKey));
            final read = updates.where((o) => !_reads.isUnread(o.updateKey));
            return ListView(
              shrinkWrap: true,
              children: [
                const ListTile(
                  title: Text(
                    'Order updates',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: MarkAllReadButton(_reads),
                ),
                if (updates.isEmpty)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: Text(
                      'No order updates right now.',
                      style: TextStyle(color: Colors.black54),
                    ),
                  )
                else
                  ...unread
                      .followedBy(read)
                      .map(
                        (order) => CustomerOrderUpdateTile(
                          order: order,
                          unread: _reads.isUnread(order.updateKey),
                          onTap: () {
                            _reads
                                .markRead(
                                  NotificationReads.customerOrderReads,
                                  [order.updateKey],
                                )
                                .catchError((Object error) {
                                  if (mounted)
                                    _warn(
                                      'Could not mark this update as read.',
                                    );
                                });
                            Navigator.pop(ctx);
                            openOrderDetails(this.context, order);
                          },
                        ),
                      ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _showProduct(Product product) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ProductSheet(
        product: product,
        isFavorite: _favorites.contains(product.id),
        onToggleFavorite: () => _toggleFavorite(product),
        onAdd: (scent, size, price, borrow, quantity) {
          _addToCart(product, scent, size, price, borrow, quantity);
          ScaffoldMessenger.of(this.context).showSnackBar(
            SnackBar(content: Text('${product.name} added to your cart')),
          );
        },
      ),
    );
  }

  void _showSubscription() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SubscriptionScreen(
          bagSubtotal: _subtotal,
          activePlan: _subscription,
          onChoose: (plan) async {
            await _subscriptionRepository.choosePlan(_customerId, plan);
          },
          onCancel: () => _subscriptionRepository.clearPlan(_customerId),
        ),
      ),
    );
  }

  Future<void> _checkout() async {
    if (_cart.isEmpty) return;
    var profile = _profile;
    if (profile == null) {
      try {
        profile = await _customerRepository.getProfile(_customerId);
      } catch (_) {
        _warn(
          'Could not load your saved address. You can enter it at checkout.',
        );
      }
    }
    final customer = CustomerProfile.fromMap(profile ?? {});
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CheckoutScreen(
          lines: _cart.values.toList(),
          subtotal: _subtotal,
          deposit: _depositTotal,
          profile: customer,
          subscription: _subscription,
          rewardPoints: _rewardPoints,
          onPlaceOrder: (order, gcashProof, preference) async {
            for (final line in order.lines) {
              final product = _catalogProducts
                  .where((p) => p.id == line.product.id)
                  .firstOrNull;
              if (product == null ||
                  product.stock.toLowerCase().contains('out of stock')) {
                throw const CheckoutIssue(
                  'An item is unavailable. Remove it from your bag and try again.',
                );
              }
            }
            final savedOrder = await _orderRepository.placeOrder(
              _customerId,
              order,
              gcashProof: gcashProof,
              addressPreference: preference,
            );
            if (!mounted) return;
            setState(() {
              _cart.clear();
              _tab = 2;
            });
            Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => OrderConfirmationScreen(
                  order: savedOrder,
                  onViewBottles: () {
                    setState(() => _tab = 3);
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
