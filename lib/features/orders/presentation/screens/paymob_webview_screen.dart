import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/order_entity.dart';
import '../cubit/order_cubit.dart';

class PaymobPaymentResult {
  final bool success;
  final OrderEntity? order;
  final String? message;

  const PaymobPaymentResult({required this.success, this.order, this.message});
}

class PaymobWebViewScreen extends StatefulWidget {
  final PaymobCheckoutSession session;

  const PaymobWebViewScreen({super.key, required this.session});

  @override
  State<PaymobWebViewScreen> createState() => _PaymobWebViewScreenState();
}

class _PaymobWebViewScreenState extends State<PaymobWebViewScreen> {
  late final WebViewController _controller;
  StreamSubscription<OrderEntity?>? _orderSub;
  bool _isLoadingPage = true;
  bool _isFinalizing = false;
  bool _hasCompleted = false;
  OrderEntity? _latestOrder;
  bool get _useExternalBrowser =>
      kIsWeb ||
      (defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    _listenToWebhookStatus();

    if (_useExternalBrowser) return;

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoadingPage = true);
          },
          onPageFinished: (url) {
            if (mounted) setState(() => _isLoadingPage = false);
            _inspectCallbackUrl(url);
          },
          onNavigationRequest: (request) {
            _inspectCallbackUrl(request.url);
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.session.checkoutUrl));
  }

  void _listenToWebhookStatus() {
    _orderSub = context
        .read<OrderCubit>()
        .watchOrder(widget.session.orderId)
        .listen((order) {
          _latestOrder = order;
          if (order == null || _hasCompleted) return;
          if (order.paymentStatus == PaymentStatus.paid &&
              order.status != OrderStatus.cancelled &&
              order.status != OrderStatus.pending) {
            _completeWith(PaymobPaymentResult(success: true, order: order));
          } else if (order.status == OrderStatus.cancelled &&
              order.paymentStatus == PaymentStatus.paid) {
            _completeWith(
              const PaymobPaymentResult(
                success: false,
                message:
                    'Payment received, but this order cannot be fulfilled. Contact the store for a refund.',
              ),
            );
          } else if (order.paymentStatus == PaymentStatus.failed) {
            _completeWith(
              const PaymobPaymentResult(
                success: false,
                message: 'Payment was declined by Paymob.',
              ),
            );
          }
        });
  }

  void _inspectCallbackUrl(String url) {
    if (_hasCompleted) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;

    final successParam = uri.queryParameters['success']?.toLowerCase();
    final pendingParam = uri.queryParameters['pending']?.toLowerCase();
    final messageParam = uri.queryParameters['data.message'];

    if (successParam == 'true') {
      if (_latestOrder?.paymentStatus == PaymentStatus.paid &&
          _latestOrder?.status != OrderStatus.cancelled &&
          _latestOrder?.status != OrderStatus.pending) {
        _completeWith(PaymobPaymentResult(success: true, order: _latestOrder));
      } else {
        setState(() => _isFinalizing = true);
        // Only the trusted webhook may confirm success, regardless of redirect parameters.
      }
    } else if (successParam == 'false' && pendingParam != 'true') {
      _completeWith(
        PaymobPaymentResult(
          success: false,
          message: messageParam ?? 'Paymob transaction was declined.',
        ),
      );
    }
  }

  void _completeWith(PaymobPaymentResult result) {
    if (_hasCompleted || !mounted) return;
    _hasCompleted = true;
    Navigator.of(context).pop(result);
  }

  Future<void> _confirmCancel() async {
    final shouldCancel = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Payment?'),
        content: const Text(
          'Your Paymob payment has not completed yet. Are you sure you want to cancel?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Continue Paying'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Cancel Payment',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
    if (shouldCancel == true) {
      _completeWith(
        const PaymobPaymentResult(
          success: false,
          message: 'Payment cancelled by customer.',
        ),
      );
    }
  }

  @override
  void dispose() {
    _orderSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmCancel();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          title: Text('Paymob Checkout (${widget.session.orderNumber})'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: _confirmCancel,
          ),
        ),
        body: _useExternalBrowser
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.lock_outline, size: 48),
                      const SizedBox(height: 16),
                      const Text(
                        'Complete payment in the secure payment tab, then return here. Confirmation is automatic.',
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        icon: const Icon(Icons.open_in_new),
                        label: const Text('Open secure payment'),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            final opened = await launchUrl(
                              Uri.parse(widget.session.checkoutUrl),
                              mode: LaunchMode.externalApplication,
                              webOnlyWindowName: '_blank',
                            );
                            if (!opened) {
                              throw Exception('Could not open payment.');
                            }
                          } catch (e) {
                            messenger.showSnackBar(
                              SnackBar(content: Text(e.toString())),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              )
            : Stack(
                children: [
                  WebViewWidget(controller: _controller),
                  if (_isLoadingPage || _isFinalizing)
                    Container(
                      color: Colors.white.withValues(alpha: 0.75),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _isFinalizing
                                  ? 'Confirming payment with Paymob...'
                                  : 'Loading Paymob secure gateway...',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.darkText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
