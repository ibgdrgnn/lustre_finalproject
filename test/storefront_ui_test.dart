import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:refillronda_application/core/app_colors.dart';
import 'package:refillronda_application/core/ronda_theme.dart';
import 'package:refillronda_application/models/product.dart';
import 'package:refillronda_application/screens/catalog_screen.dart';
import 'package:refillronda_application/screens/home_screen.dart';
import 'package:refillronda_application/widgets/common_widgets.dart';
import 'package:refillronda_application/widgets/ronda_ui.dart';

void main() {
  final list = expandProductVarieties(products);
  testWidgets('home links and navigation fit a compact screen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var action = '';
    await tester.pumpWidget(
      MaterialApp(
        theme: rondaTheme(),
        home: Scaffold(
          body: HomeScreen(
            onBrowse: () => action = 'browse',
            onCart: () => action = 'bag',
            onProduct: (_) {},
            cartCount: 3,
            displayName: 'Ashlee Nicole',
            subscription: null,
            onSubscribe: () {},
            productList: list,
            onCategoryTap: (v) => action = v,
            onRonda: () {},
          ),
          bottomNavigationBar: RondaNavBar(
            index: 0,
            onChanged: (i) => action = 'tab $i',
            items: customerNavItems,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Cart'));
    expect(action, 'bag');
    await tester.tap(find.text('Shop refills'));
    expect(action, 'browse');
    await tester.tap(find.text('Laundry'));
    expect(action, 'Laundry');
    await tester.tap(find.text('My Ronda'));
    expect(action, 'tab 3');
    expect(find.text('Home care'), findsNothing);
  });

  testWidgets('browse filters by scent, supports sorting, favorites and cart', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: rondaTheme(),
        home: Scaffold(
          body: CatalogScreen(
            onProduct: (p) => selected = p.id,
            onCart: () => selected = 'bag',
            cartCount: 0,
            productList: list,
            onToggleFavorite: (p) => selected = 'saved ${p.id}',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    ChoiceChip favorites() => tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Favorites'),
    );
    expect((favorites().avatar as Icon).color, rrFavoriteRed);
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(favorites().selected, isTrue);
    expect(favorites().selectedColor, rrGreen);
    expect(favorites().labelStyle?.color, Colors.white);
    expect((favorites().avatar as Icon).color, Colors.white);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'green apple');
    await tester.pumpAndSettle();
    expect(find.byType(ProductCard), findsOneWidget);
    await tester.tap(find.byType(ProductCard));
    expect(selected, 'dish-green-apple');
    await tester.tap(find.byTooltip('Add to favorites'));
    expect(selected, 'saved dish-green-apple');
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sort by'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Price, low to high'));
    await tester.pumpAndSettle();
    final first = tester.widget<ProductCard>(find.byType(ProductCard).first);
    expect(first.product.prices.first, 42);
    await tester.tap(find.byTooltip('Cart'));
    expect(selected, 'bag');
    expect(tester.takeException(), isNull);
  });
}
