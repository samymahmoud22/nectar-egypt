import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import '../../../products/presentation/bloc/product_bloc.dart';
import '../../../products/presentation/bloc/product_event.dart';
import '../widgets/admin_products_panel.dart';
import '../widgets/admin_text.dart';
import '../widgets/promo_editor.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../orders/domain/entities/order_entity.dart';
import '../../../products/domain/entities/product_entity.dart';
import '../../data/admin_repository.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<AuthCubit, AuthState>(
    builder: (context, state) {
      if (state is! AuthAuthenticatedState || !state.user.isAdmin) {
        return Scaffold(
          appBar: AppBar(
            title: Text(adminText(context, 'Admin access', 'دخول الإدارة')),
          ),
          body: Center(
            child: Text(
              adminText(
                context,
                'Sign in with an administrator account.',
                'سجل الدخول بحساب له صلاحية أدمن.',
              ),
            ),
          ),
        );
      }
      return const _AdminDashboardContent();
    },
  );
}

class _AdminDashboardContent extends StatefulWidget {
  const _AdminDashboardContent();

  @override
  State<_AdminDashboardContent> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<_AdminDashboardContent>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final AdminRepository _adminRepo = AdminRepository();
  OrderStatus? _orderFilter;
  late final Stream<List<OrderEntity>> _orders;
  late final Stream<List<ProductEntity>> _products;
  late final Stream<List<PromoCodeItem>> _promos;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _orders = _adminRepo.watchAllOrders();
    _products = _adminRepo.watchAllProducts();
    _promos = _adminRepo.watchPromoCodes();
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(adminText(context, 'Store management', 'إدارة المتجر')),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.greyText,
          indicatorColor: AppColors.primary,
          isScrollable: true,
          tabs: [
            Tab(
              icon: const Icon(Icons.dashboard_outlined),
              text: adminText(context, 'Overview', 'نظرة عامة'),
            ),
            Tab(
              icon: const Icon(Icons.receipt_long_outlined),
              text: adminText(context, 'Orders', 'الطلبات'),
            ),
            Tab(
              icon: const Icon(Icons.inventory_2_outlined),
              text: adminText(context, 'Products', 'المنتجات'),
            ),
            Tab(
              icon: const Icon(Icons.local_offer_outlined),
              text: adminText(context, 'Promos', 'الخصومات'),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildOverview(),
          _buildOrdersTab(),
          AdminProductsPanel(
            repository: _adminRepo,
            onChanged: () =>
                context.read<ProductBloc>().add(FetchProductsEvent()),
          ),
          _buildPromosTab(),
        ],
      ),
      floatingActionButton: _tabController.index == 3
          ? FloatingActionButton.extended(
              onPressed: () => _showPromoDialog(),
              icon: const Icon(Icons.add),
              label: Text(adminText(context, 'Add promo', 'إضافة خصم')),
            )
          : null,
    );
  }

  Widget _buildOrdersTab() {
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              FilterChip(
                label: const Text('All'),
                selected: _orderFilter == null,
                onSelected: (_) => setState(() => _orderFilter = null),
              ),
              const SizedBox(width: 8),
              ...[
                OrderStatus.pending,
                OrderStatus.confirmed,
                OrderStatus.preparing,
                OrderStatus.outForDelivery,
                OrderStatus.delivered,
                OrderStatus.cancelled,
              ].map((s) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(s.label),
                    selected: _orderFilter == s,
                    onSelected: (_) => setState(() => _orderFilter = s),
                  ),
                );
              }),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<OrderEntity>>(
            stream: _orders,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                );
              }
              if (snapshot.hasError) return _streamError();
              var orders = snapshot.data ?? [];
              if (_orderFilter != null) {
                orders = orders.where((o) => o.status == _orderFilter).toList();
              }
              if (orders.isEmpty) {
                return const Center(
                  child: Text(
                    'No orders matching filter.',
                    style: TextStyle(color: AppColors.greyText),
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: orders.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, idx) {
                  final order = orders[idx];
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              order.orderNumber,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            Chip(
                              label: Text(
                                order.status.label,
                                style: const TextStyle(fontSize: 12),
                              ),
                              backgroundColor: AppColors.primary.withValues(
                                alpha: 0.1,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${order.shippingAddress.recipientName} • ${order.shippingAddress.phone}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          order.shippingAddress.fullFormatted,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.greyText,
                          ),
                        ),
                        if (order.shippingAddress.hasGps) ...[
                          const SizedBox(height: 4),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () async {
                              final uri = Uri.parse(
                                'https://maps.google.com/?q=${order.shippingAddress.latitude},${order.shippingAddress.longitude}',
                              );
                              await launchUrl(
                                uri,
                                mode: LaunchMode.externalApplication,
                              );
                            },
                            icon: const Icon(Icons.map_outlined, size: 16),
                            label: const Text('Open GPS Pin on Maps'),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${order.paymentMethod == PaymentMethodType.cashOnDelivery ? 'COD' : 'Paymob'} (${order.paymentStatus.label})',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.greyText,
                              ),
                            ),
                            Text(
                              AppFormatters.formatPrice(order.totalAmount),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: Text(
                            adminText(context, 'Order items', 'منتجات الطلب'),
                          ),
                          children: [
                            for (final item in order.items)
                              ListTile(
                                title: Text(item.title),
                                subtitle: Text(
                                  '${item.quantity} × ${AppFormatters.formatPrice(item.unitPrice)} • ${item.unit}',
                                ),
                                trailing: Text(
                                  AppFormatters.formatPrice(item.lineTotal),
                                ),
                              ),
                            if (order.notes?.isNotEmpty == true)
                              ListTile(title: Text(order.notes!)),
                            if (order.status == OrderStatus.cancelled &&
                                order.paymentStatus == PaymentStatus.paid)
                              ListTile(
                                leading: const Icon(
                                  Icons.warning_amber,
                                  color: Colors.red,
                                ),
                                title: Text(
                                  adminText(
                                    context,
                                    'Paid order: manual refund review required',
                                    'طلب مدفوع: يحتاج مراجعة واسترداد يدوي',
                                  ),
                                ),
                              ),
                          ],
                        ),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => _showUpdateOrderSheet(order),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: const Text('Update Status & Driver'),
                          ),
                        ),
                      ],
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

  Future<void> _showUpdateOrderSheet(OrderEntity order) async {
    OrderStatus selectedStatus = order.status;
    final driverNameCtrl = TextEditingController(text: order.driverName ?? '');
    final driverPhoneCtrl = TextEditingController(
      text: order.driverPhone ?? '',
    );
    final driverVehicleCtrl = TextEditingController(
      text: order.driverVehicle ?? '',
    );
    final etaCtrl = TextEditingController(text: order.estimatedDeliveryText);
    bool saving = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                20 + MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Manage ${order.orderNumber}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<OrderStatus>(
                      key: ValueKey('status-$selectedStatus'),
                      initialValue: selectedStatus,
                      decoration: const InputDecoration(
                        labelText: 'Order Status',
                        border: OutlineInputBorder(),
                      ),
                      items:
                          [
                            OrderStatus.pending,
                            OrderStatus.confirmed,
                            OrderStatus.preparing,
                            OrderStatus.outForDelivery,
                            OrderStatus.delivered,
                            OrderStatus.cancelled,
                          ].map((s) {
                            return DropdownMenuItem(
                              value: s,
                              child: Text(s.label),
                            );
                          }).toList(),
                      onChanged: (v) {
                        if (v != null) setSheetState(() => selectedStatus = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: driverNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Courier / Driver Name',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: driverPhoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Courier Phone (+20...)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: driverVehicleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Vehicle / Plate',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: etaCtrl,
                      decoration: const InputDecoration(
                        labelText: 'ETA Text',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: saving
                            ? null
                            : () async {
                                setSheetState(() => saving = true);
                                try {
                                  await _adminRepo.updateOrderStatus(
                                    orderId: order.id,
                                    status: selectedStatus,
                                    driverName: driverNameCtrl.text.trim(),
                                    driverPhone: driverPhoneCtrl.text.trim(),
                                    driverVehicle: driverVehicleCtrl.text
                                        .trim(),
                                    estimatedDeliveryText: etaCtrl.text.trim(),
                                  );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                } catch (e) {
                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          e.toString().replaceFirst(
                                            'Exception: ',
                                            '',
                                          ),
                                        ),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                } finally {
                                  if (ctx.mounted) {
                                    setSheetState(() => saving = false);
                                  }
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        child: saving
                            ? const CircularProgressIndicator(
                                color: Colors.white,
                              )
                            : const Text('Save order status'),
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
    await Future<void>.delayed(const Duration(milliseconds: 300));
    for (final controller in [
      driverNameCtrl,
      driverPhoneCtrl,
      driverVehicleCtrl,
      etaCtrl,
    ]) {
      controller.dispose();
    }
  }

  Widget _buildOverview() => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Text(
        adminText(context, 'Your store at a glance', 'متجرك في لمحة'),
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 8),
      Text(
        adminText(
          context,
          'Order metrics cover the latest 100 orders.',
          'إحصائيات الطلبات تخص آخر ١٠٠ طلب.',
        ),
      ),
      const SizedBox(height: 24),
      StreamBuilder<List<ProductEntity>>(
        stream: _products,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _streamError();
          if (!snapshot.hasData) return const LinearProgressIndicator();
          final products = snapshot.data!;
          return Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              _metric(
                adminText(context, 'Products', 'المنتجات'),
                '${products.length}',
                Icons.inventory_2_outlined,
              ),
              _metric(
                adminText(context, 'Visible', 'ظاهر في المتجر'),
                '${products.where((p) => p.isActive).length}',
                Icons.visibility_outlined,
              ),
              _metric(
                adminText(context, 'Low stock (≤ 5)', 'مخزون قليل (≤ ٥)'),
                '${products.where((p) => p.stock > 0 && p.stock <= 5).length}',
                Icons.warning_amber,
              ),
              _metric(
                adminText(context, 'Out of stock', 'نفد المخزون'),
                '${products.where((p) => p.stock == 0).length}',
                Icons.remove_shopping_cart_outlined,
              ),
            ],
          );
        },
      ),
      const SizedBox(height: 24),
      StreamBuilder<List<OrderEntity>>(
        stream: _orders,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _streamError();
          if (!snapshot.hasData) return const LinearProgressIndicator();
          final orders = snapshot.data!;
          final revenue = orders
              .where(
                (o) =>
                    o.status == OrderStatus.delivered &&
                    o.paymentStatus == PaymentStatus.paid,
              )
              .fold(0.0, (sum, o) => sum + o.totalAmount);
          return Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              _metric(
                adminText(context, 'Recent orders', 'الطلبات الأخيرة'),
                '${orders.length}',
                Icons.receipt_long_outlined,
              ),
              _metric(
                adminText(context, 'In progress', 'قيد التنفيذ'),
                '${orders.where((o) => o.status != OrderStatus.delivered && o.status != OrderStatus.cancelled).length}',
                Icons.local_shipping_outlined,
              ),
              _metric(
                adminText(
                  context,
                  'Delivered & paid',
                  'قيمة الطلبات المسلمة والمدفوعة',
                ),
                AppFormatters.formatPrice(revenue),
                Icons.payments_outlined,
              ),
            ],
          );
        },
      ),
    ],
  );

  Widget _metric(String label, String value, IconData icon) => SizedBox(
    width: 230,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.primary),
            const SizedBox(height: 16),
            Text(value, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(label),
          ],
        ),
      ),
    ),
  );

  Widget _streamError() => Padding(
    padding: const EdgeInsets.all(24),
    child: Text(
      adminText(
        context,
        'Unable to load data. Check your connection and administrator access, then reopen this page.',
        'تعذر تحميل البيانات. راجع الاتصال وصلاحية الأدمن ثم افتح الصفحة مرة تانية.',
      ),
    ),
  );

  Widget _buildPromosTab() {
    return StreamBuilder<List<PromoCodeItem>>(
      stream: _promos,
      builder: (context, snapshot) {
        if (snapshot.hasError) return _streamError();
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final promos = snapshot.data ?? [];
        if (promos.isEmpty) {
          return const Center(
            child: Text(
              'No promo codes yet. Tap + Add Promo.',
              style: TextStyle(color: AppColors.greyText),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
          itemCount: promos.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final promo = promos[i];
            return SwitchListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppColors.border),
              ),
              title: Text(
                promo.code,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                promo.discountPercent > 0
                    ? '${promo.discountPercent.toStringAsFixed(0)}% off • Min EGP ${promo.minOrderAmount.toStringAsFixed(0)}'
                    : 'EGP ${promo.discountFixed.toStringAsFixed(0)} off • Min EGP ${promo.minOrderAmount.toStringAsFixed(0)}',
              ),
              secondary: IconButton(
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _showPromoDialog(promo),
              ),
              value: promo.isActive,
              activeThumbColor: AppColors.primary,
              onChanged: (val) async {
                try {
                  await _adminRepo.upsertPromoCode(
                    PromoCodeItem(
                      code: promo.code,
                      discountPercent: promo.discountPercent,
                      discountFixed: promo.discountFixed,
                      minOrderAmount: promo.minOrderAmount,
                      maxDiscount: promo.maxDiscount,
                      isActive: val,
                    ),
                  );
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                }
              },
            );
          },
        );
      },
    );
  }

  Future<void> _showPromoDialog([PromoCodeItem? existing]) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PromoEditor(repository: _adminRepo, existing: existing),
  );
}
