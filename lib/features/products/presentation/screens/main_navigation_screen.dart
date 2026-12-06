import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../cart/domain/entities/cart_item.dart';
import '../../../cart/presentation/cubit/cart_cubit.dart';
import '../../../favorites/presentation/cubit/favorites_cubit.dart';
import '../bloc/product_bloc.dart';
import '../bloc/product_state.dart';
import 'account_screen.dart';
import 'cart_screen.dart';
import 'explore_screen.dart';
import 'favorites_screen.dart';
import 'shop_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      ShopScreen(
        onSearchTapped: () {
          setState(() {
            _currentIndex = 1;
          });
        },
      ),
      const ExploreScreen(),
      const CartScreen(),
      const FavoritesScreen(),
      const AccountScreen(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ProductBloc, ProductState>(
      listener: (context, state) {
        if (state is ProductLoadedState) {
          context.read<CartCubit>().syncWithCatalog(state.products);
          context.read<FavoritesCubit>().syncWithCatalog(state.products);
        }
      },
      child: Scaffold(
        body: IndexedStack(index: _currentIndex, children: _screens),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 15,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(15),
              topRight: Radius.circular(15),
            ),
            child: BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: (index) {
                setState(() {
                  _currentIndex = index;
                });
              },
              type: BottomNavigationBarType.fixed,
              backgroundColor: Colors.white,
              selectedItemColor: AppColors.primary,
              unselectedItemColor: AppColors.darkText,
              selectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 12,
              ),
              elevation: 0,
              items: [
                BottomNavigationBarItem(
                  icon: const Icon(Icons.storefront_outlined),
                  activeIcon: const Icon(
                    Icons.storefront,
                    color: AppColors.primary,
                  ),
                  label: context.tr('shop'),
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.search_outlined),
                  activeIcon: const Icon(
                    Icons.search,
                    color: AppColors.primary,
                  ),
                  label: context.tr('explore'),
                ),
                BottomNavigationBarItem(
                  icon: BlocBuilder<CartCubit, List<CartItem>>(
                    builder: (context, cartItems) {
                      final totalCount = context.read<CartCubit>().totalItems;
                      return Badge(
                        label: Text(totalCount.toString()),
                        isLabelVisible: totalCount > 0,
                        backgroundColor: AppColors.primary,
                        child: const Icon(Icons.shopping_cart_outlined),
                      );
                    },
                  ),
                  activeIcon: const Icon(
                    Icons.shopping_cart,
                    color: AppColors.primary,
                  ),
                  label: context.tr('cart'),
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.favorite_border_outlined),
                  activeIcon: const Icon(
                    Icons.favorite,
                    color: AppColors.primary,
                  ),
                  label: context.tr('favourites'),
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.person_outline),
                  activeIcon: const Icon(
                    Icons.person,
                    color: AppColors.primary,
                  ),
                  label: context.tr('account'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
