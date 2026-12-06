import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/config/egypt_locations.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../addresses/domain/entities/address_entity.dart';
import '../../../addresses/presentation/cubit/address_cubit.dart';
import '../../../addresses/presentation/cubit/address_state.dart';
import '../../../addresses/presentation/screens/add_edit_address_screen.dart';
import '../../../addresses/presentation/screens/addresses_screen.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../../orders/domain/entities/order_entity.dart';
import '../../../orders/presentation/cubit/order_cubit.dart';
import '../../../orders/presentation/cubit/order_state.dart';
import '../../../orders/presentation/screens/paymob_webview_screen.dart';
import '../../../products/presentation/screens/order_failed_screen.dart';
import '../../../products/presentation/screens/order_success_screen.dart';
import '../cubit/cart_cubit.dart';

class CheckoutBottomSheet extends StatefulWidget {
  final double grandTotal;

  const CheckoutBottomSheet({super.key, required this.grandTotal});

  @override
  State<CheckoutBottomSheet> createState() => _CheckoutBottomSheetState();
}

class _CheckoutBottomSheetState extends State<CheckoutBottomSheet> {
  PaymentMethodType _selectedPayment = PaymentMethodType.cashOnDelivery;
  DeliveryType _deliveryType = DeliveryType.standard;
  final TextEditingController _promoController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  String? _appliedPromoCode;
  String? _promoDescription;
  double _discount = 0.0;
  bool _isValidatingPromo = false;
  bool _isSubmitting = false;

  static const double _codFee = 0.0; // Free Cash on Delivery in Egypt

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthCubit>().currentUser;
    if (user != null) {
      context.read<AddressCubit>().loadAddresses(user.uid);
    }
  }

  @override
  void dispose() {
    _promoController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  double _deliveryFeeFor(AddressEntity? address) {
    final gov = address?.governorate ?? 'Cairo';
    return EgyptLocations.deliveryFeeFor(
      zoneName: gov,
      isExpress: _deliveryType == DeliveryType.express,
    );
  }

  Future<void> _applyPromoCode() async {
    final code = _promoController.text.trim();
    if (code.isEmpty) return;

    setState(() => _isValidatingPromo = true);
    try {
      final result = await context.read<OrderCubit>().validatePromoCode(
        code: code,
        subtotal: widget.grandTotal,
      );
      if (!mounted) return;
      setState(() {
        _appliedPromoCode = result.code;
        _promoDescription = result.description;
        _discount = result.discountAmount;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Promo applied: ${result.description}'),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isValidatingPromo = false);
    }
  }

  Future<void> _selectOrAddAddress() async {
    final user = context.read<AuthCubit>().currentUser;
    if (user == null) {
      _promptLogin();
      return;
    }

    final addresses = context.read<AddressCubit>().state.addresses;
    if (addresses.isEmpty) {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const AddEditAddressScreen()));
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const AddressesScreen(selectionMode: true),
        ),
      );
    }
  }

  void _promptLogin() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Please log in first to place an order.'),
        backgroundColor: Colors.orange,
        behavior: SnackBarBehavior.floating,
      ),
    );
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const LogInScreen()));
  }

  Future<void> _placeOrder() async {
    final user = context.read<AuthCubit>().currentUser;
    if (user == null) {
      _promptLogin();
      return;
    }

    final address = context.read<AddressCubit>().state.selectedAddress;
    if (address == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add or select a delivery address first.'),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _selectOrAddAddress();
      return;
    }

    final cartItems = context.read<CartCubit>().state;
    if (cartItems.isEmpty) return;

    setState(() => _isSubmitting = true);
    final orderCubit = context.read<OrderCubit>();
    final cartCubit = context.read<CartCubit>();
    final navigator = Navigator.of(context);

    try {
      if (_selectedPayment == PaymentMethodType.cashOnDelivery) {
        final order = await orderCubit.placeCashOnDeliveryOrder(
          userId: user.uid,
          cartItems: cartItems,
          shippingAddress: address,
          deliveryType: _deliveryType,
          promoCode: _appliedPromoCode,
          notes: _notesController.text,
        );

        if (!mounted) return;
        if (order != null) {
          cartCubit.clearCart();
          navigator.pop();
          navigator.push(
            MaterialPageRoute(builder: (_) => OrderSuccessScreen(order: order)),
          );
        } else {
          final state = orderCubit.state;
          final msg = state is OrderFailureState ? state.message : null;
          navigator.push(
            MaterialPageRoute(
              builder: (_) => OrderFailedScreen(errorMessage: msg),
            ),
          );
        }
      } else {
        final session = await orderCubit.initiatePaymobCheckout(
          userId: user.uid,
          cartItems: cartItems,
          shippingAddress: address,
          deliveryType: _deliveryType,
          paymentMethod: _selectedPayment,
          promoCode: _appliedPromoCode,
          notes: _notesController.text,
        );

        if (!mounted) return;
        if (session == null) {
          final state = orderCubit.state;
          final msg = state is OrderFailureState ? state.message : null;
          navigator.push(
            MaterialPageRoute(
              builder: (_) => OrderFailedScreen(errorMessage: msg),
            ),
          );
          return;
        }

        final result = await navigator.push<PaymobPaymentResult>(
          MaterialPageRoute(
            builder: (_) => PaymobWebViewScreen(session: session),
          ),
        );

        if (!mounted) return;
        if (result != null && result.success) {
          cartCubit.clearCart();
          navigator.pop();
          navigator.push(
            MaterialPageRoute(
              builder: (_) => OrderSuccessScreen(order: result.order),
            ),
          );
        } else {
          navigator.push(
            MaterialPageRoute(
              builder: (_) => OrderFailedScreen(errorMessage: result?.message),
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: BlocBuilder<AddressCubit, AddressState>(
        builder: (context, addressState) {
          final address = addressState.selectedAddress;
          final deliveryFee = _deliveryFeeFor(address);
          final codExtra = _selectedPayment == PaymentMethodType.cashOnDelivery
              ? _codFee
              : 0.0;
          final finalPrice =
              (widget.grandTotal - _discount) + deliveryFee + codExtra;

          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      context.tr('checkout'),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppColors.darkText,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const Divider(),

                // 1. Delivery Address Section
                const SizedBox(height: 8),
                Text(
                  context.tr('delivery_address'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkText,
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: _selectOrAddAddress,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.inputBackground,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: address == null
                            ? Colors.orange
                            : AppColors.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          color: address == null
                              ? Colors.orange
                              : AppColors.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: address == null
                              ? const Text(
                                  'Tap to add your delivery address in Egypt',
                                  style: TextStyle(
                                    color: Colors.orange,
                                    fontWeight: FontWeight.w600,
                                  ),
                                )
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${address.label} • ${address.recipientName}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.darkText,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      address.shortSummary,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.greyText,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                        const Icon(
                          Icons.arrow_forward_ios,
                          size: 16,
                          color: AppColors.greyText,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 2. Delivery Speed Section
                const Text(
                  'Delivery Method',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkText,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _DeliveryChip(
                        title: 'Standard',
                        subtitle: AppFormatters.formatPrice(
                          EgyptLocations.deliveryFeeFor(
                            zoneName: address?.governorate ?? 'Cairo',
                            isExpress: false,
                          ),
                        ),
                        selected: _deliveryType == DeliveryType.standard,
                        onTap: () => setState(
                          () => _deliveryType = DeliveryType.standard,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DeliveryChip(
                        title: 'Express (60m)',
                        subtitle: AppFormatters.formatPrice(
                          EgyptLocations.deliveryFeeFor(
                            zoneName: address?.governorate ?? 'Cairo',
                            isExpress: true,
                          ),
                        ),
                        selected: _deliveryType == DeliveryType.express,
                        onTap: () => setState(
                          () => _deliveryType = DeliveryType.express,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // 3. Dedicated Cash on Delivery Section
                Text(
                  context.tr('cod_section'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkText,
                  ),
                ),
                const SizedBox(height: 8),
                _PaymentOptionTile(
                  icon: Icons.payments_outlined,
                  title: context.tr('cod_title'),
                  subtitle: context.tr('cod_subtitle'),
                  badgeText: 'Available',
                  selected:
                      _selectedPayment == PaymentMethodType.cashOnDelivery,
                  onTap: () => setState(
                    () => _selectedPayment = PaymentMethodType.cashOnDelivery,
                  ),
                ),
                const SizedBox(height: 14),

                // 4. Paymob Egypt Online Payment Section
                Text(
                  context.tr('paymob_section'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkText,
                  ),
                ),
                const SizedBox(height: 8),
                _PaymentOptionTile(
                  icon: Icons.credit_card_outlined,
                  title: context.tr('paymob_card'),
                  subtitle: 'Secured by Paymob Egypt 3D-Secure',
                  selected: _selectedPayment == PaymentMethodType.paymobCard,
                  onTap: () => setState(
                    () => _selectedPayment = PaymentMethodType.paymobCard,
                  ),
                ),
                const SizedBox(height: 8),
                _PaymentOptionTile(
                  icon: Icons.account_balance_wallet_outlined,
                  title: context.tr('paymob_wallet'),
                  subtitle: 'Instant wallet checkout via Paymob Egypt',
                  selected: _selectedPayment == PaymentMethodType.paymobWallet,
                  onTap: () => setState(
                    () => _selectedPayment = PaymentMethodType.paymobWallet,
                  ),
                ),
                const SizedBox(height: 16),

                // 5. Promo Code Input
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _promoController,
                        textCapitalization: TextCapitalization.characters,
                        decoration: InputDecoration(
                          hintText: 'Promo Code (e.g. EGYPT10)',
                          isDense: true,
                          filled: true,
                          fillColor: AppColors.inputBackground,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _isValidatingPromo ? null : _applyPromoCode,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.darkText,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                      child: _isValidatingPromo
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Apply'),
                    ),
                  ],
                ),
                if (_promoDescription != null) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.local_offer_outlined,
                        size: 14,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _promoDescription!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => setState(() {
                          _appliedPromoCode = null;
                          _promoDescription = null;
                          _discount = 0.0;
                          _promoController.clear();
                        }),
                        child: const Text(
                          'Remove',
                          style: TextStyle(fontSize: 12, color: Colors.red),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),

                // Delivery Notes
                TextField(
                  controller: _notesController,
                  decoration: InputDecoration(
                    hintText: 'Delivery notes (optional, e.g. call on arrival)',
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.inputBackground,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 6. Order Summary
                _SummaryLine(
                  label: 'Subtotal',
                  value: AppFormatters.formatPrice(widget.grandTotal),
                ),
                _SummaryLine(
                  label: 'Delivery (${address?.governorate ?? 'Cairo'})',
                  value: AppFormatters.formatPrice(deliveryFee),
                ),
                if (_selectedPayment == PaymentMethodType.cashOnDelivery)
                  _SummaryLine(
                    label: 'Cash on Delivery Fee',
                    value: _codFee == 0
                        ? 'Free'
                        : AppFormatters.formatPrice(_codFee),
                  ),
                if (_discount > 0)
                  _SummaryLine(
                    label: 'Promo Discount',
                    value: '-${AppFormatters.formatPrice(_discount)}',
                    valueColor: AppColors.primary,
                  ),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.darkText,
                      ),
                    ),
                    Text(
                      AppFormatters.formatPrice(finalPrice),
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Terms & Return Policy'),
                        content: const Text(
                          'Orders in Egypt can be cancelled before preparation starts. Fresh groceries may be inspected on delivery or reported within 24 hours for replacement/refund.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('OK'),
                          ),
                        ],
                      ),
                    );
                  },
                  child: const Text(
                    'By placing an order you agree to our Terms & Return Policy.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.greyText,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _placeOrder,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(19),
                      ),
                      elevation: 0,
                    ),
                    child: _isSubmitting
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text(
                            _selectedPayment == PaymentMethodType.cashOnDelivery
                                ? context.tr('place_order_cod')
                                : context.tr('pay_with_paymob'),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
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
}

class _DeliveryChip extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _DeliveryChip({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.08)
              : AppColors.inputBackground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: selected ? AppColors.primary : AppColors.darkText,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: AppColors.greyText),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? badgeText;
  final bool selected;
  final VoidCallback onTap;

  const _PaymentOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.badgeText,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.07)
              : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: selected ? AppColors.primary : AppColors.darkText,
              size: 26,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkText,
                          ),
                        ),
                      ),
                      if (badgeText != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            badgeText!,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.greyText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? AppColors.primary : AppColors.greyText,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _SummaryLine({
    required this.label,
    required this.value,
    this.valueColor = AppColors.darkText,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 14, color: AppColors.greyText),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}
