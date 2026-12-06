import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';
import '../../../../core/firebase/firebase_bootstrap.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/screens/select_location_screen.dart';
import '../../domain/entities/product_entity.dart';
import '../bloc/product_bloc.dart';
import '../bloc/product_event.dart';
import '../bloc/product_state.dart';
import '../widgets/product_card.dart';
import 'explore_screen.dart';

class ShopScreen extends StatefulWidget {
  final VoidCallback? onSearchTapped;

  const ShopScreen({super.key, this.onSearchTapped});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  final PageController _pageController = PageController();
  int _currentBannerIndex = 0;
  Timer? _carouselTimer;
  String _selectedLocation = 'Cairo, Nasr City';

  @override
  void initState() {
    super.initState();
    _loadLocation();
    final state = context.read<ProductBloc>().state;
    if (state is ProductInitialState) {
      context.read<ProductBloc>().add(FetchProductsEvent());
    }
    _startAutoPlay();
  }

  Future<void> _loadLocation() async {
    final prefs = await SharedPreferences.getInstance();
    final zone = prefs.getString('selected_zone') ?? 'Cairo';
    final area = prefs.getString('selected_area') ?? 'Nasr City';
    if (mounted) {
      setState(() {
        _selectedLocation = '$zone, $area';
      });
    }
  }

  void _startAutoPlay() {
    _carouselTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (_pageController.hasClients) {
        final nextPage = (_currentBannerIndex + 1) % 4;
        _pageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _carouselTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            context.read<ProductBloc>().add(FetchProductsEvent());
          },
          color: AppColors.primary,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                if (!FirebaseBootstrap.isReady)
                  Container(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 6,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Colors.amber.withValues(alpha: 0.5),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 18,
                          color: Colors.orange,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Demo catalog active. Run `flutterfire configure` to connect your live Firebase & Paymob Egypt backend.',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.darkText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Center(
                  child: Column(
                    children: [
                      const Icon(Icons.eco, color: AppColors.primary, size: 28),
                      const SizedBox(height: 4),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () async {
                          final changed = await Navigator.of(context).push<bool>(
                            MaterialPageRoute(
                              builder: (_) => const SelectLocationScreen(
                                returnToPrevious: true,
                              ),
                            ),
                          );
                          if (changed == true) {
                            _loadLocation();
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.location_on,
                                color: AppColors.darkText,
                                size: 18,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _selectedLocation,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.darkText,
                                ),
                              ),
                              const Icon(
                                Icons.arrow_drop_down,
                                color: AppColors.darkText,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: widget.onSearchTapped,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.inputBackground,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.search,
                            color: AppColors.greyText,
                            size: 22,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Search Store',
                            style: TextStyle(
                              color: AppColors.greyText,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                _buildPromoBanners(),
                const SizedBox(height: 24),
                BlocBuilder<ProductBloc, ProductState>(
                  builder: (context, state) {
                    if (state is ProductLoadingState ||
                        state is ProductInitialState) {
                      return _buildShimmerLoading();
                    } else if (state is ProductLoadedState) {
                      final products = state.products;

                      final exclusiveOffers = products
                          .where(
                            (p) =>
                                p.category == 'fruits' ||
                                p.category == 'vegetables',
                          )
                          .take(6)
                          .toList();

                      final bestSellers = List<ProductEntity>.from(products);
                      bestSellers.sort((a, b) => b.sold.compareTo(a.sold));
                      final topBestSellers = bestSellers.take(6).toList();

                      final pantryProducts = products
                          .where(
                            (p) =>
                                p.category == 'pantry' ||
                                p.category == 'pulses' ||
                                p.category == 'rice',
                          )
                          .toList();

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSectionHeader('Exclusive Offer', () {
                            final allExclusive = products
                                .where(
                                  (p) =>
                                      p.category == 'fruits' ||
                                      p.category == 'vegetables',
                                )
                                .toList();
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => CategoryProductsScreen(
                                  title: 'Exclusive Offer',
                                  products: allExclusive,
                                ),
                              ),
                            );
                          }),
                          const SizedBox(height: 12),
                          _buildProductHorizontalList(exclusiveOffers),
                          const SizedBox(height: 24),
                          _buildSectionHeader('Best Selling', () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => CategoryProductsScreen(
                                  title: 'Best Selling',
                                  products: bestSellers,
                                ),
                              ),
                            );
                          }),
                          const SizedBox(height: 12),
                          _buildProductHorizontalList(topBestSellers),
                          const SizedBox(height: 24),
                          _buildSectionHeader('Groceries', () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => CategoryProductsScreen(
                                  title: 'Groceries',
                                  products: pantryProducts,
                                ),
                              ),
                            );
                          }),
                          const SizedBox(height: 12),
                          _buildGroceriesCategoryList(),
                          const SizedBox(height: 16),
                          _buildProductHorizontalList(pantryProducts),
                          const SizedBox(height: 36),
                        ],
                      );
                    } else if (state is ProductErrorState) {
                      final isConnectionError =
                          state.message.contains('SocketException') ||
                          state.message.contains('Network') ||
                          state.message.contains('ClientException') ||
                          state.message.contains('HttpException');
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20.0,
                          vertical: 60.0,
                        ),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(28),
                                decoration: BoxDecoration(
                                  color: Colors.red.withValues(alpha: 0.08),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  isConnectionError
                                      ? Icons.wifi_off_rounded
                                      : Icons.error_outline_rounded,
                                  color: Colors.red,
                                  size: 80,
                                ),
                              ),
                              const SizedBox(height: 24),
                              Text(
                                isConnectionError
                                    ? 'No Internet Connection'
                                    : 'Something went wrong',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.darkText,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                isConnectionError
                                    ? 'Please check your connection and try again.'
                                    : 'Failed to load products. Please try again later.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: AppColors.greyText,
                                ),
                              ),
                              const SizedBox(height: 32),
                              SizedBox(
                                width: 180,
                                height: 50,
                                child: ElevatedButton(
                                  onPressed: () {
                                    context.read<ProductBloc>().add(
                                      FetchProductsEvent(),
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                  ),
                                  child: const Text(
                                    'Retry',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    return const SizedBox();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPromoBanners() {
    final banners = [
      _buildPromoCard(
        'Fresh Vegetables',
        'Fast Delivery across Egypt',
        'https://images.unsplash.com/photo-1597362925123-77861d3fbac7?q=80&w=600',
        const Color(0xFFF3E7DB),
      ),
      _buildPromoCard(
        'Cash on Delivery',
        'Or Pay Securely with Paymob',
        'https://images.unsplash.com/photo-1610970881699-44a5587caaec?q=80&w=600',
        const Color(0xFFEEF8F2),
      ),
      _buildPromoCard(
        'Fresh Beverages',
        'Hydration Delivered',
        'https://images.unsplash.com/photo-1622483767028-3f66f32aef97?q=80&w=600',
        const Color(0xFFE6F3F8),
      ),
      _buildPromoCard(
        'Daily Dairy',
        'Pure & Wholesome',
        'https://images.unsplash.com/photo-1550583724-b2692b85b150?q=80&w=600',
        const Color(0xFFF6F8E6),
      ),
    ];

    return Column(
      children: [
        SizedBox(
          height: 120,
          child: PageView.builder(
            controller: _pageController,
            onPageChanged: (index) {
              setState(() {
                _currentBannerIndex = index;
              });
            },
            itemCount: banners.length,
            itemBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: banners[index],
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            banners.length,
            (index) => Container(
              width: _currentBannerIndex == index ? 15 : 6,
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: _currentBannerIndex == index
                    ? AppColors.primary
                    : AppColors.lightGreyText,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPromoCard(
    String title,
    String subtitle,
    String imageUrl,
    Color bgColor,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkText,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: CachedNetworkImage(
              imageUrl: imageUrl,
              width: 90,
              height: 90,
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => const SizedBox(
                width: 90,
                height: 90,
                child: Icon(Icons.image_outlined, color: AppColors.greyText),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, VoidCallback onSeeAll) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: AppColors.darkText,
            ),
          ),
          GestureDetector(
            onTap: onSeeAll,
            child: const Text(
              'See all',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductHorizontalList(List<ProductEntity> products) {
    return SizedBox(
      height: 255,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: products.length,
        separatorBuilder: (context, index) => const SizedBox(width: 15),
        itemBuilder: (context, index) {
          return ProductCard(product: products[index]);
        },
      ),
    );
  }

  Widget _buildGroceriesCategoryList() {
    final categories = [
      {
        'title': 'Pulses',
        'bgColor': const Color(0xFFFFF6EE),
        'borderColor': const Color(0xFFFDE598),
        'icon': Icons.grain,
      },
      {
        'title': 'Rice',
        'bgColor': const Color(0xFFF3EFFA),
        'borderColor': const Color(0xFFD3B0E0),
        'icon': Icons.rice_bowl,
      },
    ];

    return SizedBox(
      height: 90,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (context, index) => const SizedBox(width: 15),
        itemBuilder: (context, index) {
          final cat = categories[index];
          return GestureDetector(
            onTap: () {
              final catName = cat['title'] as String;
              final catId = catName.toLowerCase();
              final state = context.read<ProductBloc>().state;
              if (state is ProductLoadedState) {
                final catProducts = state.products
                    .where((p) => p.category == catId)
                    .toList();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CategoryProductsScreen(
                      title: catName,
                      products: catProducts,
                    ),
                  ),
                );
              }
            },
            child: Container(
              width: 250,
              decoration: BoxDecoration(
                color: cat['bgColor'] as Color,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: cat['borderColor'] as Color,
                  width: 1,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      cat['icon'] as IconData,
                      color: AppColors.primary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    cat['title'] as String,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkText,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildShimmerLoading() {
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Shimmer.fromColors(
        baseColor: Colors.grey[200]!,
        highlightColor: Colors.grey[100]!,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(width: 180, height: 24, color: Colors.white),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 150,
                  height: 230,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                const SizedBox(width: 15),
                Container(
                  width: 150,
                  height: 230,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
