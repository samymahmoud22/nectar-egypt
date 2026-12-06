import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/firebase/firebase_bootstrap.dart';
import 'core/localization/app_locale_cubit.dart';
import 'core/notifications/push_notification_service.dart';
import 'core/theme/app_theme.dart';
import 'features/addresses/data/repositories/firestore_address_repository_impl.dart';
import 'features/addresses/presentation/cubit/address_cubit.dart';
import 'features/auth/data/repositories/firebase_auth_repository_impl.dart';
import 'features/auth/presentation/cubit/auth_cubit.dart';
import 'features/cart/data/datasources/cart_local_data_source.dart';
import 'features/cart/presentation/cubit/cart_cubit.dart';
import 'features/favorites/data/datasources/favorites_local_data_source.dart';
import 'features/favorites/presentation/cubit/favorites_cubit.dart';
import 'features/orders/data/repositories/firebase_order_repository_impl.dart';
import 'features/orders/presentation/cubit/order_cubit.dart';
import 'features/products/data/datasources/product_remote_data_source.dart';
import 'features/products/data/repositories/product_repository_impl.dart';
import 'features/products/domain/usecases/get_products_usecase.dart';
import 'features/products/presentation/bloc/product_bloc.dart';
import 'features/products/presentation/screens/splash_screen.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseBootstrap.init();
  try {
    await PushNotificationService.init(rootNavigatorKey);
  } catch (error) {
    debugPrint('Push notifications unavailable: $error');
  }
  final prefs = await SharedPreferences.getInstance();

  final cartLocalDataSource = CartLocalDataSourceImpl(sharedPreferences: prefs);
  final favoritesLocalDataSource = FavoritesLocalDataSourceImpl(
    sharedPreferences: prefs,
  );

  runApp(
    MyApp(
      prefs: prefs,
      cartLocalDataSource: cartLocalDataSource,
      favoritesLocalDataSource: favoritesLocalDataSource,
    ),
  );
}

class MyApp extends StatelessWidget {
  final SharedPreferences prefs;
  final CartLocalDataSource cartLocalDataSource;
  final FavoritesLocalDataSource favoritesLocalDataSource;

  const MyApp({
    super.key,
    required this.prefs,
    required this.cartLocalDataSource,
    required this.favoritesLocalDataSource,
  });

  @override
  Widget build(BuildContext context) {
    final productRemoteDataSource = ProductRemoteDataSourceImpl();
    final productRepository = ProductRepositoryImpl(
      remoteDataSource: productRemoteDataSource,
    );
    final getProductsUseCase = GetProductsUseCase(productRepository);
    final authRepository = FirebaseAuthRepositoryImpl();
    final addressRepository = FirestoreAddressRepositoryImpl();
    final orderRepository = FirebaseOrderRepositoryImpl();

    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<GetProductsUseCase>.value(value: getProductsUseCase),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AppLocaleCubit>(create: (_) => AppLocaleCubit(prefs)),
          BlocProvider<AuthCubit>(create: (_) => AuthCubit(authRepository)),
          BlocProvider<AddressCubit>(
            create: (_) => AddressCubit(addressRepository),
          ),
          BlocProvider<OrderCubit>(create: (_) => OrderCubit(orderRepository)),
          BlocProvider<ProductBloc>(
            create: (context) => ProductBloc(
              getProductsUseCase: context.read<GetProductsUseCase>(),
            ),
          ),
          BlocProvider<CartCubit>(
            create: (_) => CartCubit(cartLocalDataSource),
          ),
          BlocProvider<FavoritesCubit>(
            create: (_) => FavoritesCubit(favoritesLocalDataSource),
          ),
        ],
        child: BlocBuilder<AppLocaleCubit, Locale>(
          builder: (context, locale) {
            return MaterialApp(
              navigatorKey: rootNavigatorKey,
              title: 'Nectar Egypt',
              theme: AppTheme.lightTheme,
              debugShowCheckedModeBanner: false,
              locale: locale,
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: const SplashScreen(),
            );
          },
        ),
      ),
    );
  }
}
