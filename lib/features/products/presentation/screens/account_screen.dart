import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/localization/app_locale_cubit.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../addresses/presentation/cubit/address_cubit.dart';
import '../../../addresses/presentation/screens/addresses_screen.dart';
import '../../../admin/presentation/screens/admin_dashboard_screen.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import '../../../auth/presentation/screens/sign_in_screen.dart';
import '../../../orders/presentation/screens/my_orders_screen.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  void _showEditProfileDialog(BuildContext context, UserEntity user) {
    final nameCtrl = TextEditingController(text: user.name);
    final phoneCtrl = TextEditingController(text: user.phone);
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Edit Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Full Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Mobile Number'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final authCubit = context.read<AuthCubit>();
              Navigator.pop(dialogCtx);
              final error = await authCubit.updateProfile(
                name: nameCtrl.text,
                phone: AppFormatters.normalizeEgyptPhone(phoneCtrl.text),
              );
              messenger.showSnackBar(
                SnackBar(
                  content: Text(error ?? 'Profile updated successfully'),
                  backgroundColor:
                      error == null ? AppColors.primary : Colors.red,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showPaymentInfoSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Accepted Payment Methods (Egypt)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.payments_outlined, color: AppColors.primary),
              title: Text('Cash on Delivery (الدفع عند الاستلام)'),
              subtitle: Text('Pay cash directly to the courier upon delivery.'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.credit_card_outlined,
                color: AppColors.primary,
              ),
              title: Text('Paymob Egypt — Bank Cards'),
              subtitle: Text('Visa, Mastercard & Meeza secured by Paymob.'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.primary,
              ),
              title: Text('Paymob Egypt — Mobile Wallets'),
              subtitle: Text('Vodafone Cash, Orange Cash, Etisalat & WE Pay.'),
            ),
          ],
        ),
      ),
    );
  }

  void _showSettingsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Store Info & Legal Policies',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 12),
            Text(
              'Currency: Egyptian Pound (EGP)',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 8),
            Text(
              'Return Policy: Fresh groceries can be inspected at delivery or reported within 24 hours.',
              style: TextStyle(color: AppColors.greyText, fontSize: 13),
            ),
            SizedBox(height: 8),
            Text(
              'Privacy Policy: Your address and phone number are used strictly for order fulfillment and courier dispatch.',
              style: TextStyle(color: AppColors.greyText, fontSize: 13),
            ),
            SizedBox(height: 8),
            Text(
              'Payments: Handled securely via Paymob Egypt or Cash on Delivery.',
              style: TextStyle(color: AppColors.greyText, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  void _showSupportSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Customer Support',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.chat_outlined, color: AppColors.primary),
              title: const Text('WhatsApp Support'),
              subtitle: const Text('Chat with our Egypt support team'),
              onTap: () async {
                Navigator.pop(ctx);
                final uri = Uri.parse(
                  'https://wa.me/201000000000?text=Hello%20Nectar%20Egypt%20Support',
                );
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.phone_in_talk, color: AppColors.primary),
              title: const Text('Call Customer Care'),
              subtitle: const Text('+20 100 000 0000'),
              onTap: () async {
                Navigator.pop(ctx);
                final uri = Uri(scheme: 'tel', path: '+201000000000');
                await launchUrl(uri);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(context.tr('account')),
        automaticallyImplyLeading: false,
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: BlocBuilder<AuthCubit, AuthState>(
        builder: (context, authState) {
          final user = authState is AuthAuthenticatedState
              ? authState.user
              : null;

          return SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: Row(
                    children: [
                      Container(
                        width: 70,
                        height: 70,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.primary,
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            user?.initials ?? 'G',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    user?.name ?? 'Guest Shopper',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.darkText,
                                    ),
                                  ),
                                ),
                                if (user != null) ...[
                                  const SizedBox(width: 4),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      color: AppColors.primary,
                                      size: 18,
                                    ),
                                    onPressed: () =>
                                        _showEditProfileDialog(context, user),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              user != null
                                  ? (user.email.isNotEmpty
                                      ? user.email
                                      : user.phone)
                                  : 'Sign in to place & track orders',
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.greyText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Divider(color: AppColors.border, height: 1),
                if (user?.isAdmin == true)
                  _buildAccountTile(
                    Icons.admin_panel_settings_outlined,
                    context.tr('admin_panel'),
                    () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AdminDashboardScreen(),
                        ),
                      );
                    },
                    iconColor: AppColors.primary,
                    textColor: AppColors.primary,
                  ),
                _buildAccountTile(
                  Icons.shopping_bag_outlined,
                  context.tr('my_orders'),
                  () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const MyOrdersScreen(),
                      ),
                    );
                  },
                ),
                _buildAccountTile(
                  Icons.location_on_outlined,
                  context.tr('delivery_address'),
                  () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AddressesScreen(),
                      ),
                    );
                  },
                ),
                _buildAccountTile(
                  Icons.payment_outlined,
                  context.tr('payment_methods'),
                  () => _showPaymentInfoSheet(context),
                ),
                _buildAccountTile(
                  Icons.language_outlined,
                  context.tr('language'),
                  () => context.read<AppLocaleCubit>().toggleLocale(),
                ),
                _buildAccountTile(
                  Icons.support_agent_outlined,
                  context.tr('customer_support'),
                  () => _showSupportSheet(context),
                ),
                _buildAccountTile(
                  Icons.settings_outlined,
                  context.tr('store_policies'),
                  () => _showSettingsSheet(context),
                ),
                if (user != null)
                  _buildAccountTile(
                    Icons.logout_outlined,
                    context.tr('logout'),
                    () async {
                      final navigator = Navigator.of(context);
                      context.read<AddressCubit>().clear();
                      await context.read<AuthCubit>().signOut();
                      navigator.pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const SignInScreen()),
                        (route) => false,
                      );
                    },
                    iconColor: Colors.red,
                    textColor: Colors.red,
                  )
                else
                  _buildAccountTile(
                    Icons.login,
                    context.tr('signin_create'),
                    () {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const SignInScreen()),
                        (route) => false,
                      );
                    },
                    iconColor: AppColors.primary,
                    textColor: AppColors.primary,
                  ),
                const SizedBox(height: 40),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildAccountTile(
    IconData icon,
    String title,
    VoidCallback onTap, {
    Color iconColor = AppColors.darkText,
    Color textColor = AppColors.darkText,
  }) {
    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 4,
          ),
          leading: Icon(icon, color: iconColor, size: 24),
          title: Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
          trailing: const Icon(
            Icons.arrow_forward_ios,
            color: AppColors.darkText,
            size: 16,
          ),
          onTap: onTap,
        ),
        const Divider(
          color: AppColors.border,
          height: 1,
          indent: 20,
          endIndent: 20,
        ),
      ],
    );
  }
}
