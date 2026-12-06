import 'package:flutter/material.dart';
import '../../data/admin_repository.dart';
import 'admin_text.dart';

class PromoEditor extends StatefulWidget {
  final AdminRepository repository;
  final PromoCodeItem? existing;
  const PromoEditor({super.key, required this.repository, this.existing});
  @override
  State<PromoEditor> createState() => _PromoEditorState();
}

class _PromoEditorState extends State<PromoEditor> {
  final _form = GlobalKey<FormState>();
  late final List<TextEditingController> _controllers;
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _controllers = [
      TextEditingController(text: p?.code ?? ''),
      TextEditingController(text: '${p?.discountPercent ?? 10}'),
      TextEditingController(text: '${p?.discountFixed ?? 0}'),
      TextEditingController(text: '${p?.minOrderAmount ?? 0}'),
      TextEditingController(text: p?.maxDiscount?.toString() ?? ''),
    ];
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.upsertPromoCode(
        PromoCodeItem(
          code: _controllers[0].text.trim().toUpperCase(),
          discountPercent: double.parse(_controllers[1].text),
          discountFixed: double.parse(_controllers[2].text),
          minOrderAmount: double.parse(_controllers[3].text),
          maxDiscount: double.tryParse(_controllers[4].text),
          isActive: widget.existing?.isActive ?? true,
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: Text(adminText(context, 'Promotion', 'كود الخصم')),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < _controllers.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextFormField(
                      controller: _controllers[i],
                      enabled: !_busy && (i != 0 || widget.existing == null),
                      keyboardType: i == 0
                          ? TextInputType.text
                          : const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                      decoration: InputDecoration(
                        labelText: adminText(
                          context,
                          [
                            'Code',
                            'Percent (0–100)',
                            'Fixed discount (when percent is 0)',
                            'Minimum order (EGP)',
                            'Discount cap (optional)',
                          ][i],
                          [
                            'الكود',
                            'النسبة (٠–١٠٠)',
                            'مبلغ الخصم (لما النسبة صفر)',
                            'الحد الأدنى للطلب',
                            'أقصى خصم (اختياري)',
                          ][i],
                        ),
                      ),
                      validator: (text) {
                        if (i == 0) {
                          return RegExp(
                                r'^[A-Z0-9_-]{2,30}$',
                              ).hasMatch((text ?? '').trim().toUpperCase())
                              ? null
                              : adminText(
                                  context,
                                  'Use 2–30 letters/numbers',
                                  'استخدم ٢–٣٠ حرف إنجليزي أو رقم',
                                );
                        }
                        if (i == 4 && (text == null || text.trim().isEmpty)) {
                          return null;
                        }
                        final number = double.tryParse(text ?? '');
                        if (number == null ||
                            !number.isFinite ||
                            number < 0 ||
                            (i == 1 && number > 100)) {
                          return adminText(
                            context,
                            'Invalid value',
                            'قيمة غير صحيحة',
                          );
                        }
                        return null;
                      },
                    ),
                  ),
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(adminText(context, 'Cancel', 'إلغاء')),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(
            adminText(
              context,
              _busy ? 'Saving…' : 'Save',
              _busy ? 'جارٍ الحفظ…' : 'حفظ',
            ),
          ),
        ),
      ],
    ),
  );
}
