import 'package:ecommerce/features/admin/data/admin_repository.dart';
import 'package:ecommerce/features/admin/domain/product_validation.dart';
import 'package:ecommerce/features/admin/presentation/screens/admin_dashboard_screen.dart';
import 'package:ecommerce/features/admin/presentation/widgets/admin_products_panel.dart';
import 'package:ecommerce/features/admin/presentation/widgets/product_editor.dart';
import 'package:ecommerce/features/auth/domain/entities/user_entity.dart';
import 'package:ecommerce/features/auth/domain/repositories/auth_repository.dart';
import 'package:ecommerce/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:ecommerce/features/cart/data/datasources/cart_local_data_source.dart';
import 'package:ecommerce/features/cart/presentation/cubit/cart_cubit.dart';
import 'package:ecommerce/features/products/domain/entities/product_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const product = ProductEntity(
  id: 42,
  title: 'Apples',
  description: 'Fresh',
  category: 'fruits',
  price: 50,
  originalPrice: 65,
  image: '',
  sold: 9,
  views: 20,
  stock: 3,
  nutrition: 'Fiber',
  rating: 4.2,
  reviewCount: 5,
);

class FakeAdminRepository extends AdminRepository {
  ProductEntity? saved;
  ProductEntity? deleted;
  bool failSave = false;
  @override
  Stream<List<ProductEntity>> watchAllProducts() => Stream.value([product]);
  @override
  Future<void> upsertProduct(
    ProductEntity value, {
    ProductEntity? existing,
  }) async {
    if (failSave) throw Exception('Connection failed');
    saved = value;
  }

  @override
  Future<void> deleteProduct(ProductEntity value) async {
    deleted = value;
  }
}

class GuestAuthRepository implements AuthRepository {
  @override
  Stream<UserEntity?> get authStateChanges => Stream.value(null);
  @override
  UserEntity? get currentUser => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget app(Widget child, {bool arabic = false}) => MaterialApp(
  locale: Locale(arabic ? 'ar' : 'en'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: Scaffold(body: child),
);

void main() {
  test(
    'rejects invalid product prices, fractional stock and unsafe image URLs',
    () {
      for (final price in ['-2', '0', 'NaN', 'Infinity', 'abc']) {
        expect(ProductValidation.price(price), isNotNull);
      }
      expect(ProductValidation.price('12.50'), isNull);
      expect(ProductValidation.stock('2.5'), isNotNull);
      expect(ProductValidation.stock('-1'), isNotNull);
      expect(ProductValidation.stock('0'), isNull);
      expect(ProductValidation.imageUrl('javascript:alert(1)'), isNotNull);
      expect(
        ProductValidation.imageUrl('https://example.com/apple.png'),
        isNull,
      );
      expect(() => ProductValidation.validate(product), returnsNormally);
    },
  );

  test(
    'catalog sync removes deleted products including an entirely empty catalog',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cart = CartCubit(CartLocalDataSourceImpl(sharedPreferences: prefs));
      cart.addToCart(product);
      cart.syncWithCatalog([]);
      expect(cart.state, isEmpty);
      cart.addToCart(product);
      cart.syncWithCatalog(const [
        ProductEntity(
          id: 7,
          title: 'Other',
          description: '',
          category: 'fruits',
          price: 1,
          image: '',
          sold: 0,
          views: 0,
        ),
      ]);
      expect(cart.state, isEmpty);
      await cart.close();
    },
  );

  testWidgets('guest cannot mount administrator controls', (tester) async {
    final auth = AuthCubit(GuestAuthRepository());
    await tester.pumpWidget(
      BlocProvider.value(value: auth, child: app(const AdminDashboardScreen())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sign in with an administrator account.'), findsOneWidget);
    expect(find.byType(AdminProductsPanel), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await auth.close();
  });

  testWidgets(
    'editing preserves discount and metadata; clearing discount is supported',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = FakeAdminRepository();
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () {
                showDialog<void>(
                  context: context,
                  builder: (_) =>
                      ProductEditor(repository: repository, existing: product),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Updated apples');
      await tester.enterText(fields.at(3), '');
      await tester.tap(find.text('Save product'));
      await tester.pumpAndSettle();
      expect(repository.saved?.title, 'Updated apples');
      expect(repository.saved?.originalPrice, isNull);
      expect(repository.saved?.rating, 4.2);
      expect(repository.saved?.nutrition, 'Fiber');
      expect(repository.saved?.sold, 9);
    },
  );

  testWidgets('save failure stays in editor and displays retryable error', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = FakeAdminRepository()..failSave = true;
    await tester.pumpWidget(
      app(ProductEditor(repository: repository, existing: product)),
    );
    await tester.tap(find.text('Save product'));
    await tester.pumpAndSettle();
    expect(find.text('Exception: Connection failed'), findsOneWidget);
    expect(find.byType(ProductEditor), findsOneWidget);
    expect(repository.saved, isNull);
  });

  testWidgets('search filters products and delete requires confirmation', (
    tester,
  ) async {
    final repository = FakeAdminRepository();
    await tester.pumpWidget(
      app(AdminProductsPanel(repository: repository, onChanged: () {})),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pumpAndSettle();
    expect(find.text('No products found'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '42');
    await tester.pumpAndSettle();
    expect(find.text('Apples'), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(repository.deleted, isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repository.deleted, isNull);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(repository.deleted?.id, 42);
  });

  testWidgets('Arabic product controls fit a narrow mobile screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      app(
        AdminProductsPanel(repository: FakeAdminRepository(), onChanged: () {}),
        arabic: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('إضافة منتج'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('إضافة منتج'));
    await tester.pumpAndSettle();
    expect(find.text('اسم المنتج'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
