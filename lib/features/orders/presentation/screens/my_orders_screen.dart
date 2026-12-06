import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/empty_state_widget.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../cart/presentation/cubit/cart_cubit.dart';
import '../../../products/presentation/bloc/product_bloc.dart';
import '../../../products/presentation/bloc/product_state.dart';
import '../../../products/presentation/screens/track_order_screen.dart';
import '../../domain/entities/order_entity.dart';
import '../cubit/order_cubit.dart';

class MyOrdersScreen extends StatelessWidget {
  const MyOrdersScreen({super.key});

  Color _statusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.delivered:
        return AppColors.primary;
      case OrderStatus.cancelled:
        return Colors.red;
      case OrderStatus.outForDelivery:
        return Colors.blue;
      case OrderStatus.preparing:
      case OrderStatus.confirmed:
        return Colors.orange;
      case OrderStatus.pending:
        return AppColors.greyText;
    }
  }

  void _reorder(BuildContext context, OrderEntity order) {
    final productState = context.read<ProductBloc>().state;
    if (productState is! ProductLoadedState) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Catalog is still loading, please wait.')),
      );
      return;
    }
    final catalog = {for (final p in productState.products) p.id: p};
    final cartCubit = context.read<CartCubit>();
    int addedCount = 0;
    for (final item in order.items) {
      final latest = catalog[item.productId];
      if (latest != null && latest.isInStock) {
        if (cartCubit.addToCart(latest, quantity: item.quantity)) {
          addedCount++;
        }
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          addedCount > 0
              ? '$addedCount items from ${order.orderNumber} added to your cart!'
              : 'Items from this order are currently unavailable.',
        ),
        backgroundColor: addedCount > 0 ? AppColors.primary : Colors.orange,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthCubit>().currentUser;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(context.tr('my_orders')),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: user == null
          ? const EmptyStateWidget(
              icon: Icons.lock_outline,
              title: 'Sign in required',
              description: 'Please log in to view and track your orders.',
            )
          : StreamBuilder<List<OrderEntity>>(
              stream: context.read<OrderCubit>().watchUserOrders(user.uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  );
                }

                if (snapshot.hasError) {
                  return EmptyStateWidget(
                    icon: Icons.error_outline,
                    title: 'Could not load orders',
                    description: snapshot.error.toString(),
                    iconColor: Colors.red,
                  );
                }

                final orders = snapshot.data ?? [];
                if (orders.isEmpty) {
                  return const EmptyStateWidget(
                    icon: Icons.receipt_long_outlined,
                    title: 'No orders yet',
                    description:
                        'When you place an order via Cash on Delivery or Paymob, you can track it live here.',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(20),
                  itemCount: orders.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    final statusColor = _statusColor(order.status);
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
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
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.darkText,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  order.status.label,
                                  style: TextStyle(
                                    color: statusColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            AppFormatters.formatDateTime(order.createdAt),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.greyText,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${order.items.length} items  •  ${order.shippingAddress.area}, ${order.shippingAddress.governorate}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.darkText,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(
                                order.paymentMethod ==
                                        PaymentMethodType.cashOnDelivery
                                    ? Icons.payments_outlined
                                    : Icons.credit_card_outlined,
                                size: 16,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  order.paymentMethod ==
                                          PaymentMethodType.cashOnDelivery
                                      ? 'Cash on Delivery'
                                      : 'Paymob (${order.paymentStatus.label})',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.greyText,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Text(
                                AppFormatters.formatPrice(order.totalAmount),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.darkText,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 22),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => TrackOrderScreen(
                                          orderId: order.id,
                                          initialOrder: order,
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.local_shipping_outlined,
                                    size: 18,
                                  ),
                                  label: Text(context.tr('track_order')),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.primary,
                                    side: const BorderSide(
                                      color: AppColors.primary,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: () => _reorder(context, order),
                                icon: const Icon(Icons.replay, size: 18),
                                label: Text(context.tr('reorder')),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.darkText,
                                  side: const BorderSide(
                                    color: AppColors.border,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                              if (order.canCancel) ...[
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: () async {
                                    final err = await context
                                        .read<OrderCubit>()
                                        .cancelOrder(order.id);
                                    if (err != null && context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(err),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                    }
                                  },
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.red,
                                    side: const BorderSide(color: Colors.red),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Text(context.tr('cancel')),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
