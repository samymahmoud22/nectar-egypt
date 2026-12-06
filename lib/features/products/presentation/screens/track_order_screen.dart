import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/empty_state_widget.dart';
import '../../../orders/domain/entities/order_entity.dart';
import '../../../orders/presentation/cubit/order_cubit.dart';

class TrackOrderScreen extends StatelessWidget {
  final String orderId;
  final OrderEntity? initialOrder;

  const TrackOrderScreen({
    super.key,
    required this.orderId,
    this.initialOrder,
  });

  Future<void> _callDriver(BuildContext context, String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Driver phone: $phone')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Track Order'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: StreamBuilder<OrderEntity?>(
        initialData: initialOrder,
        stream: context.read<OrderCubit>().watchOrder(orderId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              snapshot.data == null) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          final order = snapshot.data;
          if (order == null) {
            return const EmptyStateWidget(
              icon: Icons.search_off_outlined,
              title: 'Order not found',
              description: 'We could not load live tracking for this order.',
            );
          }

          final currentStep = order.status.stepIndex;
          final isCancelled = order.status == OrderStatus.cancelled;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.inputBackground,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Order: ${order.orderNumber}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppColors.darkText,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isCancelled
                                  ? 'Order Cancelled'
                                  : 'ETA: ${order.estimatedDeliveryText}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.greyText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: (isCancelled ? Colors.red : AppColors.primary)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          order.status.label,
                          style: TextStyle(
                            color: isCancelled ? Colors.red : AppColors.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Payment & Total summary card
                Container(
                  width: double.infinity,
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
                            order.paymentMethod ==
                                    PaymentMethodType.cashOnDelivery
                                ? 'Cash on Delivery (الدفع عند الاستلام)'
                                : 'Paid Online via Paymob',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.darkText,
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
                      const SizedBox(height: 6),
                      Text(
                        order.paymentMethod == PaymentMethodType.cashOnDelivery
                            ? 'Please keep ${AppFormatters.formatPrice(order.totalAmount)} ready for the courier.'
                            : 'Payment Status: ${order.paymentStatus.label}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.greyText,
                        ),
                      ),
                      const Divider(height: 18),
                      Text(
                        'Deliver to: ${order.shippingAddress.recipientName}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        order.shippingAddress.fullFormatted,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.greyText,
                          height: 1.35,
                        ),
                      ),
                      if (order.shippingAddress.hasGps) ...[
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: () async {
                            final uri = Uri.parse(
                              'https://maps.google.com/?q=${order.shippingAddress.latitude},${order.shippingAddress.longitude}',
                            );
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          },
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.map_outlined,
                                size: 15,
                                color: AppColors.primary,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'View Pinned Location on Maps',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                const Text(
                  'Delivery Status',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkText,
                  ),
                ),
                const SizedBox(height: 20),

                if (isCancelled)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.cancel_outlined, color: Colors.red),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'This order was cancelled.',
                            style: TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  _buildStepItem(
                    title: 'Order Placed & Confirmed',
                    time: _timeForStep(order, OrderStatus.confirmed) ??
                        AppFormatters.formatTime(order.createdAt),
                    description: 'Your order was received by our Egypt store.',
                    isDone: currentStep >= 0,
                    isActive: currentStep == 0,
                    isLast: false,
                  ),
                  _buildStepItem(
                    title: 'Packed & Ready',
                    time: _timeForStep(order, OrderStatus.preparing) ?? '--:--',
                    description: 'Items packed and checked for quality.',
                    isDone: currentStep >= 1,
                    isActive: currentStep == 1,
                    isLast: false,
                  ),
                  _buildStepItem(
                    title: 'Out for Delivery',
                    time:
                        _timeForStep(order, OrderStatus.outForDelivery) ??
                        '--:--',
                    description: 'Courier is on the way to your address.',
                    isDone: currentStep >= 2,
                    isActive: currentStep == 2,
                    isLast: false,
                  ),
                  _buildStepItem(
                    title: 'Delivered',
                    time: _timeForStep(order, OrderStatus.delivered) ?? '--:--',
                    description: 'Order handed over to customer.',
                    isDone: currentStep >= 3,
                    isActive: currentStep == 3,
                    isLast: true,
                  ),
                ],

                const SizedBox(height: 28),
                const Text(
                  'Delivery Partner',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkText,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 25,
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.1,
                        ),
                        child: const Icon(
                          Icons.delivery_dining,
                          color: AppColors.primary,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order.driverName ?? 'Assigning nearest courier...',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppColors.darkText,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              order.driverVehicle ??
                                  'Courier details appear once dispatched',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.greyText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (order.driverPhone != null &&
                          order.driverPhone!.isNotEmpty)
                        IconButton(
                          onPressed: () =>
                              _callDriver(context, order.driverPhone!),
                          icon: const Icon(Icons.phone_in_talk),
                          color: AppColors.primary,
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.primary.withValues(
                              alpha: 0.1,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'Order Items',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkText,
                  ),
                ),
                const SizedBox(height: 12),
                ...order.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${item.quantity}x ${item.title} (${item.unit})',
                            style: const TextStyle(color: AppColors.darkText),
                          ),
                        ),
                        Text(
                          AppFormatters.formatPrice(item.lineTotal),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String? _timeForStep(OrderEntity order, OrderStatus target) {
    final matches = order.statusHistory.where((h) => h.status == target);
    if (matches.isEmpty) return null;
    return AppFormatters.formatTime(matches.last.timestamp);
  }

  Widget _buildStepItem({
    required String title,
    required String time,
    required String description,
    required bool isDone,
    required bool isLast,
    bool isActive = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: isDone ? AppColors.primary : Colors.white,
                border: Border.all(
                  color: isDone || isActive
                      ? AppColors.primary
                      : AppColors.border,
                  width: 2,
                ),
                shape: BoxShape.circle,
              ),
              child: isDone
                  ? const Icon(Icons.check, color: Colors.white, size: 14)
                  : isActive
                  ? Center(
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  : null,
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 50,
                color: isDone ? AppColors.primary : AppColors.border,
              ),
          ],
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: isDone || isActive
                          ? AppColors.darkText
                          : AppColors.greyText,
                    ),
                  ),
                  Text(
                    time,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDone ? AppColors.darkText : AppColors.greyText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: const TextStyle(fontSize: 13, color: AppColors.greyText),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
