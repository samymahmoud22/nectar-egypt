import 'package:flutter/material.dart';
import '../../../products/domain/entities/product_entity.dart';
import '../../data/admin_repository.dart';
import 'admin_text.dart';
import 'product_editor.dart';

class AdminProductsPanel extends StatefulWidget {
  final AdminRepository repository;
  final VoidCallback onChanged;
  const AdminProductsPanel({
    super.key,
    required this.repository,
    required this.onChanged,
  });
  @override
  State<AdminProductsPanel> createState() => _AdminProductsPanelState();
}

class _AdminProductsPanelState extends State<AdminProductsPanel> {
  late Stream<List<ProductEntity>> _stream;
  String _query = '';
  String _filter = 'all';
  final Set<int> _busy = {};
  bool _seeding = false;

  @override
  void initState() {
    super.initState();
    _stream = widget.repository.watchAllProducts();
  }

  Future<void> _edit([ProductEntity? product]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          ProductEditor(repository: widget.repository, existing: product),
    );
    if (saved == true) widget.onChanged();
  }

  Future<void> _action(ProductEntity product, String action) async {
    if (action == 'edit') return _edit(product);
    if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(adminText(ctx, 'Delete product?', 'حذف المنتج؟')),
          content: Text(
            '${product.title}\n\n${adminText(ctx, 'It will be removed from the catalog. Existing orders keep their history.', 'هيتشال من الكتالوج، والطلبات السابقة هتفضل محفوظة.')}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(adminText(ctx, 'Cancel', 'إلغاء')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(adminText(ctx, 'Delete', 'حذف')),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() => _busy.add(product.id));
    try {
      if (action == 'delete') {
        await widget.repository.deleteProduct(product);
      } else {
        await widget.repository.setProductVisibility(
          product,
          !product.isActive,
        );
      }
      widget.onChanged();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy.remove(product.id));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: 300,
              child: TextField(
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: adminText(
                    context,
                    'Search name, category or ID',
                    'ابحث بالاسم أو القسم أو الرقم',
                  ),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (v) =>
                    setState(() => _query = v.trim().toLowerCase()),
              ),
            ),
            FilledButton.icon(
              onPressed: () => _edit(),
              icon: const Icon(Icons.add),
              label: Text(adminText(context, 'Add product', 'إضافة منتج')),
            ),
          ],
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            for (final f in [
              ('all', 'All', 'الكل'),
              ('active', 'Visible', 'ظاهر'),
              ('hidden', 'Hidden', 'مخفي'),
              ('low', 'Low stock (≤ 5)', 'مخزون قليل (≤ ٥)'),
              ('out', 'Out of stock', 'نفد المخزون'),
            ])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  label: Text(adminText(context, f.$2, f.$3)),
                  selected: _filter == f.$1,
                  onSelected: (_) => setState(() => _filter = f.$1),
                ),
              ),
          ],
        ),
      ),
      Expanded(
        child: StreamBuilder<List<ProductEntity>>(
          stream: _stream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      adminText(
                        context,
                        'Could not load products. Check access and connection.',
                        'تعذر تحميل المنتجات. راجع الاتصال وصلاحية الحساب.',
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(
                        () => _stream = widget.repository.watchAllProducts(),
                      ),
                      child: Text(
                        adminText(context, 'Retry', 'إعادة المحاولة'),
                      ),
                    ),
                  ],
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final all = snapshot.data!;
            final products = all.where((p) {
              final matches = '${p.title} ${p.category} ${p.id}'
                  .toLowerCase()
                  .contains(_query);
              return matches &&
                  switch (_filter) {
                    'active' => p.isActive,
                    'hidden' => !p.isActive,
                    'low' => p.stock > 0 && p.stock <= 5,
                    'out' => p.stock == 0,
                    _ => true,
                  };
            }).toList();
            if (products.isEmpty) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.inventory_2_outlined, size: 48),
                    const SizedBox(height: 12),
                    Text(
                      adminText(context, 'No products found', 'لا توجد منتجات'),
                    ),
                    if (all.isEmpty)
                      TextButton(
                        onPressed: _seeding
                            ? null
                            : () async {
                                setState(() => _seeding = true);
                                try {
                                  await widget.repository.seedInitialCatalog();
                                  widget.onChanged();
                                } catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(e.toString())),
                                    );
                                  }
                                } finally {
                                  if (mounted) setState(() => _seeding = false);
                                }
                              },
                        child: Text(
                          adminText(
                            context,
                            'Add sample catalog',
                            'إضافة منتجات تجريبية',
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: products.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final p = products[index];
                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(12),
                    leading: SizedBox(
                      width: 52,
                      height: 52,
                      child: p.image.isEmpty
                          ? const Icon(Icons.image_outlined)
                          : Image.network(
                              p.image,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) =>
                                  const Icon(Icons.broken_image_outlined),
                            ),
                    ),
                    title: Text(
                      p.title,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${p.price.toStringAsFixed(2)} EGP • ${p.unit}\n${p.category} • ${adminText(context, 'Stock', 'المخزون')}: ${p.stock} • ${p.isActive ? adminText(context, 'Visible', 'ظاهر') : adminText(context, 'Hidden', 'مخفي')}',
                    ),
                    isThreeLine: true,
                    onTap: _busy.contains(p.id) ? null : () => _edit(p),
                    trailing: _busy.contains(p.id)
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : PopupMenuButton<String>(
                            onSelected: (action) => _action(p, action),
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text(
                                  adminText(context, 'Edit', 'تعديل'),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'visibility',
                                child: Text(
                                  p.isActive
                                      ? adminText(context, 'Hide', 'إخفاء')
                                      : adminText(context, 'Show', 'إظهار'),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(
                                  adminText(context, 'Delete', 'حذف'),
                                  style: const TextStyle(color: Colors.red),
                                ),
                              ),
                            ],
                          ),
                  ),
                );
              },
            );
          },
        ),
      ),
    ],
  );
}
