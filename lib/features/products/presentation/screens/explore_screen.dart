import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/product_entity.dart';
import '../bloc/product_bloc.dart';
import '../bloc/product_state.dart';
import '../widgets/product_card.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  final List<String> _selectedCategories = [];
  String _selectedSort = 'Popularity';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showFilterBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                        const Text(
                          'Filters',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkText,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setSheetState(() {
                              _selectedCategories.clear();
                              _selectedSort = 'Popularity';
                            });
                            setState(() {});
                          },
                          child: const Text(
                            'Clear All',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: 12),
                    const Text(
                      'Categories',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.darkText,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final cat in const [
                      {'id': 'fruits', 'label': 'Fruits'},
                      {'id': 'vegetables', 'label': 'Vegetables'},
                      {'id': 'meats', 'label': 'Meat & Fish'},
                      {'id': 'pantry', 'label': 'Pantry Staples'},
                      {'id': 'pulses', 'label': 'Pulses & Lentils'},
                      {'id': 'rice', 'label': 'Rice & Grains'},
                      {'id': 'beverages', 'label': 'Beverages'},
                      {'id': 'dairy', 'label': 'Bakery & Dairy'},
                    ])
                      CheckboxListTile(
                        title: Text(
                          cat['label']!,
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppColors.darkText,
                          ),
                        ),
                        value: _selectedCategories.contains(cat['id']),
                        activeColor: AppColors.primary,
                        controlAffinity: ListTileControlAffinity.leading,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        onChanged: (bool? value) {
                          setSheetState(() {
                            if (value == true) {
                              _selectedCategories.add(cat['id']!);
                            } else {
                              _selectedCategories.remove(cat['id']);
                            }
                          });
                          setState(() {});
                        },
                      ),
                    const SizedBox(height: 16),
                    const Text(
                      'Sort By',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.darkText,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final sortOption in const [
                      'Popularity',
                      'Price: Low to High',
                      'Price: High to Low',
                    ])
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          _selectedSort == sortOption
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          color: _selectedSort == sortOption
                              ? AppColors.primary
                              : AppColors.greyText,
                        ),
                        title: Text(
                          sortOption,
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppColors.darkText,
                          ),
                        ),
                        onTap: () {
                          setSheetState(() {
                            _selectedSort = sortOption;
                          });
                          setState(() {});
                        },
                      ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(19),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'Apply Filter',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Find Products'),
        automaticallyImplyLeading: false,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value.trim().toLowerCase();
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search Store',
                      prefixIcon: const Icon(
                        Icons.search,
                        color: AppColors.greyText,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(
                                Icons.clear,
                                color: AppColors.greyText,
                              ),
                              onPressed: () {
                                setState(() {
                                  _searchController.clear();
                                  _searchQuery = '';
                                });
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: AppColors.inputBackground,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.inputBackground,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.tune, color: AppColors.darkText),
                    onPressed: () => _showFilterBottomSheet(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: BlocBuilder<ProductBloc, ProductState>(
              builder: (context, state) {
                if (state is ProductLoadedState) {
                  final allProducts = state.products;
                  final hasActiveFilters =
                      _selectedCategories.isNotEmpty ||
                      _selectedSort != 'Popularity';

                  if (_searchQuery.isNotEmpty || hasActiveFilters) {
                    var filteredResults = List<ProductEntity>.from(allProducts);

                    if (_searchQuery.isNotEmpty) {
                      filteredResults = filteredResults.where((p) {
                        return p.title.toLowerCase().contains(_searchQuery) ||
                            p.category.toLowerCase().contains(_searchQuery) ||
                            p.description.toLowerCase().contains(_searchQuery);
                      }).toList();
                    }

                    if (_selectedCategories.isNotEmpty) {
                      filteredResults = filteredResults.where((p) {
                        return _selectedCategories.contains(
                          p.category.toLowerCase(),
                        );
                      }).toList();
                    }

                    if (_selectedSort == 'Price: Low to High') {
                      filteredResults.sort(
                        (a, b) => a.price.compareTo(b.price),
                      );
                    } else if (_selectedSort == 'Price: High to Low') {
                      filteredResults.sort(
                        (a, b) => b.price.compareTo(a.price),
                      );
                    } else if (_selectedSort == 'Popularity') {
                      filteredResults.sort(
                        (a, b) => b.views.compareTo(a.views),
                      );
                    }

                    return _buildSearchResults(filteredResults);
                  }

                  return _buildCategoryGrid(allProducts);
                } else if (state is ProductLoadingState) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  );
                } else {
                  return const Center(child: Text('Load products to explore.'));
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults(List<ProductEntity> results) {
    if (results.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, size: 60, color: AppColors.greyText),
            SizedBox(height: 12),
            Text(
              'No products found matching your search',
              style: TextStyle(color: AppColors.greyText),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.72,
        crossAxisSpacing: 15,
        mainAxisSpacing: 15,
      ),
      itemCount: results.length,
      itemBuilder: (context, index) {
        return ProductCard(product: results[index]);
      },
    );
  }

  Widget _buildCategoryGrid(List<ProductEntity> allProducts) {
    final categories = [
      {
        'id': 'fruits',
        'title': 'Fresh Fruits',
        'bgColor': AppColors.categoryFruitsBackground,
        'borderColor': AppColors.categoryFruitsBorder,
        'image':
            'https://images.unsplash.com/photo-1464965911861-746a04b4bca6?q=80&w=300',
      },
      {
        'id': 'vegetables',
        'title': 'Fresh Vegetables',
        'bgColor': AppColors.categoryFruitsBackground,
        'borderColor': AppColors.categoryFruitsBorder,
        'image':
            'https://images.unsplash.com/photo-1546470427-e26264be0b11?q=80&w=300',
      },
      {
        'id': 'meats',
        'title': 'Meat & Fish',
        'bgColor': AppColors.categoryMeatBackground,
        'borderColor': AppColors.categoryMeatBorder,
        'image':
            'https://images.unsplash.com/photo-1604503468506-a8da13d82791?q=80&w=300',
      },
      {
        'id': 'pantry',
        'title': 'Pantry Staples',
        'bgColor': AppColors.categoryOilBackground,
        'borderColor': AppColors.categoryOilBorder,
        'image':
            'https://images.unsplash.com/photo-1474979266404-7eaacbcd87c5?q=80&w=300',
      },
      {
        'id': 'pulses',
        'title': 'Pulses & Lentils',
        'bgColor': AppColors.categoryPantryBackground,
        'borderColor': AppColors.categoryPantryBorder,
        'image':
            'https://images.unsplash.com/photo-1585996766644-48c0817c16c0?q=80&w=300',
      },
      {
        'id': 'rice',
        'title': 'Rice & Grains',
        'bgColor': AppColors.categoryDairyBackground,
        'borderColor': AppColors.categoryDairyBorder,
        'image':
            'https://images.unsplash.com/photo-1586201375761-83865001e31c?q=80&w=300',
      },
      {
        'id': 'dairy',
        'title': 'Bakery & Dairy',
        'bgColor': AppColors.categoryBakeryBackground,
        'borderColor': AppColors.categoryBakeryBorder,
        'image':
            'https://images.unsplash.com/photo-1550583724-b2692b85b150?q=80&w=300',
      },
      {
        'id': 'beverages',
        'title': 'Beverages',
        'bgColor': AppColors.categoryBeveragesBackground,
        'borderColor': AppColors.categoryBeveragesBorder,
        'image':
            'https://images.unsplash.com/photo-1621506289937-a8e4df240d0b?q=80&w=300',
      },
    ];

    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.9,
        crossAxisSpacing: 15,
        mainAxisSpacing: 15,
      ),
      itemCount: categories.length,
      itemBuilder: (context, index) {
        final cat = categories[index];
        return GestureDetector(
          onTap: () {
            final categoryId = cat['id'] as String;
            final catProducts = allProducts.where((p) {
              return p.category == categoryId;
            }).toList();

            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => CategoryProductsScreen(
                  title: cat['title'] as String,
                  products: catProducts,
                ),
              ),
            );
          },
          child: Container(
            decoration: BoxDecoration(
              color: cat['bgColor'] as Color,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: cat['borderColor'] as Color,
                width: 1.5,
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: CachedNetworkImage(
                      imageUrl: cat['image'] as String,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => const Icon(
                        Icons.category_outlined,
                        size: 40,
                        color: AppColors.greyText,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  cat['title'] as String,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkText,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class CategoryProductsScreen extends StatelessWidget {
  final String title;
  final List<ProductEntity> products;

  const CategoryProductsScreen({
    super.key,
    required this.title,
    required this.products,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: products.isEmpty
          ? const Center(
              child: Text(
                'No products in this category',
                style: TextStyle(color: AppColors.greyText, fontSize: 16),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.72,
                crossAxisSpacing: 15,
                mainAxisSpacing: 15,
              ),
              itemCount: products.length,
              itemBuilder: (context, index) {
                return ProductCard(product: products[index]);
              },
            ),
    );
  }
}
