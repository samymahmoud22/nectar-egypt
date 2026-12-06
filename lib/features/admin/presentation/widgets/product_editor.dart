import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../products/domain/entities/product_entity.dart';
import '../../data/admin_repository.dart';
import '../../domain/product_validation.dart';
import 'admin_text.dart';

class ProductEditor extends StatefulWidget {
  final AdminRepository repository;
  final ProductEntity? existing;
  const ProductEditor({super.key, required this.repository, this.existing});

  @override
  State<ProductEditor> createState() => _ProductEditorState();
}

class _ProductEditorState extends State<ProductEditor> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _fields;
  late final int _id;
  late bool _active;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _id = p?.id ?? DateTime.now().microsecondsSinceEpoch;
    _active = p?.isActive ?? true;
    _fields = {
      'title': TextEditingController(text: p?.title ?? ''),
      'category': TextEditingController(text: p?.category ?? 'fruits'),
      'price': TextEditingController(text: p?.price.toString() ?? ''),
      'originalPrice': TextEditingController(
        text: p?.originalPrice?.toString() ?? '',
      ),
      'stock': TextEditingController(text: p?.stock.toString() ?? '0'),
      'unit': TextEditingController(text: p?.unit ?? '1kg'),
      'description': TextEditingController(text: p?.description ?? ''),
      'nutrition': TextEditingController(text: p?.nutrition ?? ''),
      'image': TextEditingController(text: p?.image ?? ''),
    };
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String value(String key) => _fields[key]!.text.trim();

  Future<void> _upload() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (file == null) return;
      final url = await widget.repository.uploadProductImage(file, _id);
      if (mounted) setState(() => _fields['image']!.text = url);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final old = widget.existing;
      await widget.repository.upsertProduct(
        ProductEntity(
          id: _id,
          title: value('title'),
          description: value('description'),
          category: value('category'),
          price: double.parse(value('price')),
          originalPrice: double.tryParse(value('originalPrice')),
          stock: int.parse(value('stock')),
          unit: value('unit'),
          image: value('image'),
          nutrition: value('nutrition'),
          sold: old?.sold ?? 0,
          views: old?.views ?? 0,
          rating: old?.rating ?? 0,
          reviewCount: old?.reviewCount ?? 0,
          isActive: _active,
        ),
        existing: old,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    String key,
    String en,
    String ar, {
    String? Function(String?)? validator,
    bool numeric = false,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: _fields[key],
      enabled: !_busy,
      validator: validator,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      maxLines: lines,
      decoration: InputDecoration(
        labelText: adminText(context, en, ar),
        border: const OutlineInputBorder(),
      ),
      onChanged: key == 'image' ? (_) => setState(() {}) : null,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final image = value('image');
    return PopScope(
      canPop: !_busy,
      child: Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.existing == null
                        ? adminText(context, 'Add product', 'إضافة منتج')
                        : adminText(context, 'Edit product', 'تعديل المنتج'),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 24),
                  _field(
                    'title',
                    'Product name',
                    'اسم المنتج',
                    validator: ProductValidation.requiredText,
                  ),
                  _field(
                    'category',
                    'Category',
                    'القسم',
                    validator: ProductValidation.requiredText,
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _field(
                          'price',
                          'Price (EGP)',
                          'السعر (ج.م)',
                          numeric: true,
                          validator: ProductValidation.price,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _field(
                          'originalPrice',
                          'Before discount',
                          'السعر قبل الخصم',
                          numeric: true,
                          validator: (text) {
                            if (text == null || text.trim().isEmpty) {
                              return null;
                            }
                            final original = double.tryParse(text.trim());
                            final price = double.tryParse(value('price'));
                            return original == null ||
                                    !original.isFinite ||
                                    price == null ||
                                    original <= price
                                ? adminText(
                                    context,
                                    'Must exceed price',
                                    'لازم يكون أعلى من السعر',
                                  )
                                : null;
                          },
                        ),
                      ),
                    ],
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _field(
                          'stock',
                          'Stock',
                          'المخزون',
                          numeric: true,
                          validator: ProductValidation.stock,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _field(
                          'unit',
                          'Unit / pack size',
                          'الوحدة / حجم العبوة',
                          validator: ProductValidation.requiredText,
                        ),
                      ),
                    ],
                  ),
                  _field('description', 'Description', 'الوصف', lines: 3),
                  _field(
                    'nutrition',
                    'Nutrition (optional)',
                    'القيمة الغذائية (اختياري)',
                    lines: 2,
                  ),
                  _field(
                    'image',
                    'Image URL (HTTPS)',
                    'رابط الصورة (HTTPS)',
                    validator: ProductValidation.imageUrl,
                  ),
                  if (image.isNotEmpty &&
                      ProductValidation.imageUrl(image) == null)
                    Image.network(
                      image,
                      height: 120,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.broken_image_outlined, size: 64),
                    ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: _busy ? null : _upload,
                      icon: const Icon(Icons.upload),
                      label: Text(
                        adminText(context, 'Upload image', 'رفع صورة'),
                      ),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _active,
                    title: Text(
                      adminText(context, 'Visible in store', 'ظاهر في المتجر'),
                    ),
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _active = v),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: _busy ? null : () => Navigator.pop(context),
                        child: Text(adminText(context, 'Cancel', 'إلغاء')),
                      ),
                      FilledButton.icon(
                        onPressed: _busy ? null : _save,
                        icon: _busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.check),
                        label: Text(
                          adminText(context, 'Save product', 'حفظ المنتج'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
