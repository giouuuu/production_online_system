import 'package:flutter/material.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product_variant.dart';
import 'package:production_inventory_system/features/inventory/1_domain/services/inventory_enrollment_service.dart';

class ItemEnrollmentScreenProvider extends StatelessWidget {
  const ItemEnrollmentScreenProvider({super.key});

  @override
  Widget build(BuildContext context) {
    return const ItemEnrollmentScreen();
  }
}

class ItemEnrollmentScreen extends StatefulWidget {
  const ItemEnrollmentScreen({super.key});

  @override
  State<ItemEnrollmentScreen> createState() => _ItemEnrollmentScreenState();
}

class _ItemEnrollmentScreenState extends State<ItemEnrollmentScreen> {
  List<InventoryProduct> _products = <InventoryProduct>[];
  List<InventoryProductVariant> _selectedVariants = <InventoryProductVariant>[];
  String? _selectedProductId;
  String? _lastWarehouseId;
  bool _isLoadingProducts = false;
  bool _isLoadingVariants = false;

  InventoryProduct? get _selectedProduct {
    if (_selectedProductId == null) {
      return null;
    }

    return _products.cast<InventoryProduct?>().firstWhere(
      (InventoryProduct? product) => product?.id == _selectedProductId,
      orElse: () => null,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;

    if (warehouseId != null && warehouseId != _lastWarehouseId) {
      _lastWarehouseId = warehouseId;
      _loadProducts(warehouseId: warehouseId);
    }
  }

  Future<void> _loadProducts({required String warehouseId}) async {
    setState(() {
      _isLoadingProducts = true;
      _selectedProductId = null;
      _selectedVariants = <InventoryProductVariant>[];
    });

    try {
      final List<InventoryProduct> products =
          await getIt<InventoryEnrollmentService>().fetchProducts(
            warehouseId: warehouseId,
          );

      if (!mounted) {
        return;
      }

      setState(() {
        _products = products;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showSnackBar('Unable to load products: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingProducts = false;
        });
      }
    }
  }

  Future<void> _loadVariants({
    required String warehouseId,
    required String productId,
  }) async {
    setState(() {
      _isLoadingVariants = true;
      _selectedVariants = <InventoryProductVariant>[];
    });

    try {
      final List<InventoryProductVariant> variants =
          await getIt<InventoryEnrollmentService>().fetchProductVariants(
            warehouseId: warehouseId,
            productId: productId,
          );

      if (!mounted) {
        return;
      }

      setState(() {
        _selectedVariants = variants;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showSnackBar('Unable to load variants: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingVariants = false;
        });
      }
    }
  }

  Future<void> _openCreateProductSheet() async {
    final AppSessionController session = AppSessionScope.of(context);
    final String? warehouseId = session.selectedWarehouse?.id;
    final String warehouseName =
        session.selectedWarehouse?.name ?? 'Selected Warehouse';

    if (warehouseId == null) {
      _showSnackBar('Select a warehouse first before creating a product.');
      return;
    }

    final _ProductDraft? draft = await showModalBottomSheet<_ProductDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return _CreateProductSheet(warehouseName: warehouseName);
      },
    );

    if (draft == null || !mounted) {
      return;
    }

    try {
      final InventoryProduct product = await getIt<InventoryEnrollmentService>()
          .createProduct(
            warehouseId: warehouseId,
            productCode: draft.code,
            productName: draft.name,
            category: draft.category,
            brand: draft.brand,
            description: draft.description,
          );

      if (!mounted) {
        return;
      }

      await _loadProducts(warehouseId: warehouseId);
      setState(() {
        _selectedProductId = product.id;
      });
      await _loadVariants(warehouseId: warehouseId, productId: product.id);
      _showSnackBar('Product saved to Supabase.');
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showSnackBar('Unable to create product: $error');
    }
  }

  Future<void> _openAddVariantSheet(InventoryProduct product) async {
    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;

    if (warehouseId == null) {
      _showSnackBar('Select a warehouse first before adding variants.');
      return;
    }

    final _VariantDraft? draft = await showModalBottomSheet<_VariantDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return _AddVariantSheet(productCode: product.productCode);
      },
    );

    if (draft == null || !mounted) {
      return;
    }

    try {
      final List<InventoryProductVariant> createdVariants =
          await getIt<InventoryEnrollmentService>().createProductVariants(
            warehouseId: warehouseId,
            productId: product.id,
            productCode: product.productCode,
            colors: draft.colors,
            sizes: draft.sizes,
            unit: draft.unit,
            costPrice: 0,
            sellingPrice: 0,
            reorderLevel: draft.reorderLevel,
            initialQuantity: draft.initialQuantity,
          );

      if (!mounted) {
        return;
      }

      await _loadProducts(warehouseId: warehouseId);
      setState(() {
        _selectedProductId = product.id;
      });
      await _loadVariants(warehouseId: warehouseId, productId: product.id);
      _showSnackBar('${createdVariants.length} variants saved to Supabase.');
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showSnackBar('Unable to create variants: $error');
    }
  }

  Future<void> _toggleProductSelection(InventoryProduct product) async {
    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;

    if (warehouseId == null) {
      return;
    }

    if (_selectedProductId == product.id) {
      setState(() {
        _selectedProductId = null;
        _selectedVariants = <InventoryProductVariant>[];
      });
      return;
    }

    setState(() {
      _selectedProductId = product.id;
    });

    await _loadVariants(warehouseId: warehouseId, productId: product.id);
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final AppSessionController session = AppSessionScope.of(context);
    final bool useTable = MediaQuery.sizeOf(context).width >= 1100;
    final InventoryProduct? selectedProduct = _selectedProduct;

    return Padding(
      padding: EdgeInsets.all(context.tokens.pagePadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _EnrollmentHeader(
            warehouseName:
                session.selectedWarehouse?.name ?? 'No warehouse selected',
            onCreateProduct: _openCreateProductSheet,
            productCount: _products.length,
            hasSelectedProduct: selectedProduct != null,
          ),
          SizedBox(height: context.tokens.sectionGap),
          Expanded(
            child: useTable
                ? selectedProduct == null
                      ? _ProductsTableCard(
                          products: _products,
                          selectedProductId: _selectedProductId,
                          isLoading: _isLoadingProducts,
                          onProductSelected: _toggleProductSelection,
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              flex: 6,
                              child: _ProductsTableCard(
                                products: _products,
                                selectedProductId: _selectedProductId,
                                isLoading: _isLoadingProducts,
                                onProductSelected: _toggleProductSelection,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 5,
                              child: _ProductDetailsCard(
                                product: selectedProduct,
                                variants: _selectedVariants,
                                isLoadingVariants: _isLoadingVariants,
                                onAddVariant: () =>
                                    _openAddVariantSheet(selectedProduct),
                                onClose: () {
                                  setState(() {
                                    _selectedProductId = null;
                                    _selectedVariants =
                                        <InventoryProductVariant>[];
                                  });
                                },
                              ),
                            ),
                          ],
                        )
                : Column(
                    children: <Widget>[
                      Expanded(
                        child: _ProductsListCard(
                          products: _products,
                          selectedProductId: _selectedProductId,
                          isLoading: _isLoadingProducts,
                          onProductSelected: _toggleProductSelection,
                        ),
                      ),
                      if (selectedProduct != null) ...<Widget>[
                        const SizedBox(height: 16),
                        Expanded(
                          child: _ProductDetailsCard(
                            product: selectedProduct,
                            variants: _selectedVariants,
                            isLoadingVariants: _isLoadingVariants,
                            onAddVariant: () =>
                                _openAddVariantSheet(selectedProduct),
                            onClose: () {
                              setState(() {
                                _selectedProductId = null;
                                _selectedVariants = <InventoryProductVariant>[];
                              });
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _EnrollmentHeader extends StatelessWidget {
  const _EnrollmentHeader({
    required this.warehouseName,
    required this.onCreateProduct,
    required this.productCount,
    required this.hasSelectedProduct,
  });

  final String warehouseName;
  final VoidCallback onCreateProduct;
  final int productCount;
  final bool hasSelectedProduct;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = context.theme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          SizedBox(
            width: 560,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Item Enrollment',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  hasSelectedProduct
                      ? 'Product selected. Tap it again or use close to collapse details.'
                      : 'Create a product, then select it to open the variant details panel.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Warehouse: $warehouseName',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: context.shellSoftTextColor,
                  ),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              _MiniPill(
                label: '$productCount product${productCount == 1 ? '' : 's'}',
              ),
              FilledButton.icon(
                onPressed: onCreateProduct,
                icon: const Icon(Icons.add_box_rounded),
                label: const Text('Create Product'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProductsTableCard extends StatelessWidget {
  const _ProductsTableCard({
    required this.products,
    required this.selectedProductId,
    required this.isLoading,
    required this.onProductSelected,
  });

  final List<InventoryProduct> products;
  final String? selectedProductId;
  final bool isLoading;
  final Future<void> Function(InventoryProduct product) onProductSelected;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = context.theme;

    return _CardShell(
      title: 'Products',
      description:
          'Products are loaded from the selected warehouse in Supabase.',
      child: isLoading
          ? const Center(child: CircularProgressIndicator())
          : products.isEmpty
          ? _EmptyProductsState()
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const <DataColumn>[
                  DataColumn(label: Text('Code')),
                  DataColumn(label: Text('Product')),
                  DataColumn(label: Text('Category')),
                  DataColumn(label: Text('Variants')),
                ],
                rows: products.map((InventoryProduct product) {
                  final bool isSelected = product.id == selectedProductId;
                  final TextStyle? rowStyle = theme.textTheme.bodyMedium
                      ?.copyWith(
                        color: isSelected
                            ? context.shellPrimaryTextColor
                            : context.shellMutedTextColor,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      );

                  return DataRow(
                    selected: isSelected,
                    onSelectChanged: (_) => onProductSelected(product),
                    cells: <DataCell>[
                      DataCell(Text(product.productCode, style: rowStyle)),
                      DataCell(Text(product.productName, style: rowStyle)),
                      DataCell(Text(product.category ?? '-', style: rowStyle)),
                      DataCell(
                        Text('${product.variantCount}', style: rowStyle),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
    );
  }
}

class _ProductsListCard extends StatelessWidget {
  const _ProductsListCard({
    required this.products,
    required this.selectedProductId,
    required this.isLoading,
    required this.onProductSelected,
  });

  final List<InventoryProduct> products;
  final String? selectedProductId;
  final bool isLoading;
  final Future<void> Function(InventoryProduct product) onProductSelected;

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      title: 'Products',
      description:
          'Products are loaded from the selected warehouse in Supabase.',
      child: isLoading
          ? const Center(child: CircularProgressIndicator())
          : products.isEmpty
          ? _EmptyProductsState()
          : ListView.separated(
              itemCount: products.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (BuildContext context, int index) {
                final InventoryProduct product = products[index];
                final bool isSelected = product.id == selectedProductId;

                return Material(
                  color: isSelected
                      ? context.shellCanvasColor
                      : context.shellPanelMutedColor,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => onProductSelected(product),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  product.productName,
                                  style: context.theme.textTheme.titleMedium
                                      ?.copyWith(
                                        color: context.shellPrimaryTextColor,
                                      ),
                                ),
                              ),
                              _MiniPill(label: product.productCode),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '${product.category ?? 'Uncategorized'} • ${product.variantCount} variant${product.variantCount == 1 ? '' : 's'}',
                            style: context.theme.textTheme.bodyMedium?.copyWith(
                              color: context.shellMutedTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _ProductDetailsCard extends StatelessWidget {
  const _ProductDetailsCard({
    required this.product,
    required this.variants,
    required this.isLoadingVariants,
    required this.onAddVariant,
    required this.onClose,
  });

  final InventoryProduct? product;
  final List<InventoryProductVariant> variants;
  final bool isLoadingVariants;
  final VoidCallback? onAddVariant;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    if (product == null) {
      return const _CardShell(
        title: 'Product Details',
        description: 'Select a product first to manage its variant matrix.',
        child: _EmptyDetailsState(),
      );
    }

    return _CardShell(
      title: '${product!.productName} Details',
      description: 'Variants shown here are loaded from Supabase.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              _MiniPill(label: product!.productCode),
              _MiniPill(label: product!.category ?? 'Uncategorized'),
            ],
          ),
          if ((product!.description ?? '').trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            Text(
              product!.description!,
              style: context.theme.textTheme.bodyMedium?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Variants',
                  style: context.theme.textTheme.titleMedium?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: isLoadingVariants ? null : onAddVariant,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Variant'),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: onClose,
                tooltip: 'Collapse details',
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: isLoadingVariants
                ? const Center(child: CircularProgressIndicator())
                : variants.isEmpty
                ? const _EmptyVariantState()
                : ListView.separated(
                    itemCount: variants.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (BuildContext context, int index) {
                      final InventoryProductVariant variant = variants[index];
                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: context.shellPanelMutedColor,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: context.shellBorderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    variant.sku,
                                    style: context.theme.textTheme.titleMedium
                                        ?.copyWith(
                                          color: context.shellPrimaryTextColor,
                                        ),
                                  ),
                                ),
                                _MiniPill(
                                  label: _variantAttributeLabel(variant),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Unit: ${variant.unit} • On hand: ${variant.quantityOnHand} • Reorder: ${variant.reorderLevel}',
                              style: context.theme.textTheme.bodyMedium
                                  ?.copyWith(
                                    color: context.shellMutedTextColor,
                                  ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({
    required this.title,
    required this.description,
    required this.child,
  });

  final String title;
  final String description;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: context.theme.textTheme.titleLarge?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: context.theme.textTheme.bodyMedium?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          const SizedBox(height: 20),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _EmptyProductsState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Text(
        'No products found in this warehouse yet. Use Create Product to save the first one.',
        style: context.theme.textTheme.bodyMedium?.copyWith(
          color: context.shellMutedTextColor,
        ),
      ),
    );
  }
}

class _EmptyDetailsState extends StatelessWidget {
  const _EmptyDetailsState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        'Choose a product from the list to open its details.',
        style: context.theme.textTheme.bodyMedium?.copyWith(
          color: context.shellMutedTextColor,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _EmptyVariantState extends StatelessWidget {
  const _EmptyVariantState();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Text(
        'This product does not have variants yet. Tap Add Variant to create and save them.',
        style: context.theme.textTheme.bodyMedium?.copyWith(
          color: context.shellMutedTextColor,
        ),
      ),
    );
  }
}

class _MiniPill extends StatelessWidget {
  const _MiniPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(context.tokens.pillRadius),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Text(
        label,
        style: context.theme.textTheme.labelLarge?.copyWith(
          color: context.shellPrimaryTextColor,
        ),
      ),
    );
  }
}

class _CreateProductSheet extends StatefulWidget {
  const _CreateProductSheet({required this.warehouseName});

  final String warehouseName;

  @override
  State<_CreateProductSheet> createState() => _CreateProductSheetState();
}

class _CreateProductSheetState extends State<_CreateProductSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeController;
  late final TextEditingController _nameController;
  late final TextEditingController _categoryController;
  late final TextEditingController _brandController;
  late final TextEditingController _descriptionController;

  @override
  void initState() {
    super.initState();
    _codeController = TextEditingController();
    _nameController = TextEditingController();
    _categoryController = TextEditingController(text: 'Apparel');
    _brandController = TextEditingController();
    _descriptionController = TextEditingController();
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _categoryController.dispose();
    _brandController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SheetShell(
      title: 'Create Product',
      description:
          'Create the base product first. Variants will be managed from the product details screen.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _SheetField(
              controller: _codeController,
              label: 'Product Code',
              hintText: 'PTEE-001',
              validator: _requiredValidator,
            ),
            const SizedBox(height: 16),
            _SheetField(
              controller: _nameController,
              label: 'Product Name',
              hintText: 'Plain Tee',
              validator: _requiredValidator,
            ),
            const SizedBox(height: 16),
            _SheetField(
              controller: _categoryController,
              label: 'Category',
              hintText: 'Apparel',
            ),
            const SizedBox(height: 16),
            _SheetField(
              controller: _brandController,
              label: 'Brand',
              hintText: 'Core Basics',
            ),
            const SizedBox(height: 16),
            _SheetField(
              controller: _descriptionController,
              label: 'Description',
              hintText: 'Simple catalog description for enrollment.',
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            Text(
              'Warehouse: ${widget.warehouseName}',
              style: context.theme.textTheme.bodyMedium?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: <Widget>[
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      final FormState? form = _formKey.currentState;
                      if (form == null || !form.validate()) {
                        return;
                      }

                      Navigator.of(context).pop(
                        _ProductDraft(
                          code: _codeController.text.trim().toUpperCase(),
                          name: _nameController.text.trim(),
                          category: _nullable(_categoryController.text),
                          brand: _nullable(_brandController.text),
                          description: _nullable(_descriptionController.text),
                        ),
                      );
                    },
                    child: const Text('Save Product'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String? _requiredValidator(String? value) {
    if ((value?.trim().isEmpty ?? true)) {
      return 'This field is required.';
    }
    return null;
  }

  String? _nullable(String value) {
    final String trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

class _AddVariantSheet extends StatefulWidget {
  const _AddVariantSheet({required this.productCode});

  final String productCode;

  @override
  State<_AddVariantSheet> createState() => _AddVariantSheetState();
}

class _AddVariantSheetState extends State<_AddVariantSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  static const List<String> _sizeOptions = <String>[
    'XS',
    'S',
    'M',
    'L',
    'XL',
    '2XL',
    '3XL',
    '28',
    '30',
    '32',
    '34',
    '36',
    '38',
    '40',
  ];

  late final TextEditingController _colorsController;
  late final TextEditingController _customSizesController;
  late final TextEditingController _unitController;
  late final TextEditingController _reorderController;
  late final TextEditingController _initialQuantityController;
  late final Set<String> _selectedSizes;

  @override
  void initState() {
    super.initState();
    _colorsController = TextEditingController();
    _customSizesController = TextEditingController();
    _unitController = TextEditingController(text: 'pcs');
    _reorderController = TextEditingController(text: '10');
    _initialQuantityController = TextEditingController(text: '0');
    _selectedSizes = <String>{'S', 'M', 'L'};
  }

  @override
  void dispose() {
    _colorsController.dispose();
    _customSizesController.dispose();
    _unitController.dispose();
    _reorderController.dispose();
    _initialQuantityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SheetShell(
      title: 'Add Variant',
      description:
          'Create one or more variants for ${widget.productCode}. Add sizes only for one variant per size, or add colors too for a full color and size matrix.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _SheetField(
              controller: _colorsController,
              label: 'Colors (Optional)',
              hintText: 'Black, White',
              maxLines: 3,
              helperText: 'Leave blank to create a single variant per size.',
            ),
            const SizedBox(height: 16),
            _MultiSelectChipField(
              label: 'Sizes',
              helperText:
                  'Select as many sizes as you need, then add custom sizes below if they are not listed.',
              options: _sizeOptions,
              selectedValues: _selectedSizes,
              onToggle: _toggleSize,
            ),
            const SizedBox(height: 16),
            _SheetField(
              controller: _customSizesController,
              label: 'Custom Sizes (Optional)',
              hintText: 'Petite, 4, 4.5',
              maxLines: 2,
              helperText: 'Separate custom sizes with commas.',
              validator: _sizesValidator,
            ),
            const SizedBox(height: 16),
            _SheetField(
              controller: _unitController,
              label: 'Unit',
              hintText: 'pcs',
              validator: _requiredValidator,
            ),
            const SizedBox(height: 16),
            _SheetField(
              controller: _reorderController,
              label: 'Reorder Level',
              hintText: '10',
              keyboardType: TextInputType.number,
              validator: _nonNegativeIntegerValidator,
            ),
            const SizedBox(height: 16),
            _SheetField(
              controller: _initialQuantityController,
              label: 'Initial Quantity',
              hintText: '0',
              keyboardType: TextInputType.number,
              validator: _nonNegativeIntegerValidator,
            ),
            const SizedBox(height: 24),
            Row(
              children: <Widget>[
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      final FormState? form = _formKey.currentState;
                      if (form == null || !form.validate()) {
                        return;
                      }

                      Navigator.of(context).pop(
                        _VariantDraft(
                          colors: _splitValues(_colorsController.text),
                          sizes: _resolvedSizes,
                          unit: _unitController.text.trim(),
                          reorderLevel: int.parse(
                            _reorderController.text.trim(),
                          ),
                          initialQuantity: int.parse(
                            _initialQuantityController.text.trim(),
                          ),
                        ),
                      );
                    },
                    child: const Text('Add Variants'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String? _requiredValidator(String? value) {
    if ((value?.trim().isEmpty ?? true)) {
      return 'This field is required.';
    }
    return null;
  }

  String? _sizesValidator(String? value) {
    if (_resolvedSizes.isEmpty) {
      return 'Select or enter at least one size.';
    }
    return null;
  }

  String? _nonNegativeIntegerValidator(String? value) {
    final int? parsed = int.tryParse((value ?? '').trim());
    if (parsed == null || parsed < 0) {
      return 'Enter a valid non-negative whole number.';
    }
    return null;
  }

  List<String> _splitValues(String raw) {
    return raw
        .split(RegExp(r'[\n,]+'))
        .map((String value) => value.trim())
        .where((String value) => value.isNotEmpty)
        .toSet()
        .toList();
  }

  List<String> get _resolvedSizes {
    return <String>{
      ..._selectedSizes,
      ..._splitValues(_customSizesController.text),
    }.toList();
  }

  void _toggleSize(String size) {
    setState(() {
      if (_selectedSizes.contains(size)) {
        _selectedSizes.remove(size);
      } else {
        _selectedSizes.add(size);
      }
    });
  }
}

class _SheetShell extends StatelessWidget {
  const _SheetShell({
    required this.title,
    required this.description,
    required this.child,
  });

  final String title;
  final String description;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight, maxWidth: 720),
        child: Material(
          color: context.shellPanelColor,
          borderRadius: BorderRadius.circular(28),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            title,
                            style: context.theme.textTheme.headlineMedium
                                ?.copyWith(
                                  color: context.shellPrimaryTextColor,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            description,
                            style: context.theme.textTheme.bodyMedium?.copyWith(
                              color: context.shellMutedTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetField extends StatelessWidget {
  const _SheetField({
    required this.controller,
    required this.label,
    required this.hintText,
    this.maxLines = 1,
    this.keyboardType,
    this.validator,
    this.helperText,
  });

  final TextEditingController controller;
  final String label;
  final String hintText;
  final int maxLines;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final String? helperText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: context.theme.textTheme.labelLarge?.copyWith(
            color: context.shellPrimaryTextColor,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          validator: validator,
          decoration: InputDecoration(
            hintText: hintText,
            helperText: helperText,
            filled: true,
            fillColor: context.shellPanelMutedColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: context.shellBorderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: context.shellBorderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: context.shellAccentColor),
            ),
          ),
        ),
      ],
    );
  }
}

class _MultiSelectChipField extends StatelessWidget {
  const _MultiSelectChipField({
    required this.label,
    required this.options,
    required this.selectedValues,
    required this.onToggle,
    this.helperText,
  });

  final String label;
  final List<String> options;
  final Set<String> selectedValues;
  final ValueChanged<String> onToggle;
  final String? helperText;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: context.shellPrimaryTextColor,
          ),
        ),
        if (helperText != null) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            helperText!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: options.map((String option) {
            final bool isSelected = selectedValues.contains(option);
            return FilterChip(
              label: Text(option),
              selected: isSelected,
              onSelected: (_) => onToggle(option),
              showCheckmark: false,
              selectedColor: context.shellAccentColor.withValues(alpha: 0.16),
              backgroundColor: context.shellPanelMutedColor,
              side: BorderSide(
                color: isSelected
                    ? context.shellAccentColor
                    : context.shellBorderColor,
              ),
              labelStyle: theme.textTheme.labelLarge?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _ProductDraft {
  const _ProductDraft({
    required this.code,
    required this.name,
    required this.category,
    required this.brand,
    required this.description,
  });

  final String code;
  final String name;
  final String? category;
  final String? brand;
  final String? description;
}

class _VariantDraft {
  const _VariantDraft({
    required this.colors,
    required this.sizes,
    required this.unit,
    required this.initialQuantity,
    required this.reorderLevel,
  });

  final List<String> colors;
  final List<String> sizes;
  final String unit;
  final int initialQuantity;
  final int reorderLevel;
}

String _variantAttributeLabel(InventoryProductVariant variant) {
  final String color = variant.color.trim();
  final String size = variant.size.trim();
  if (color.isEmpty || color.toLowerCase() == 'standard') {
    return size;
  }
  return '$color/$size';
}
