import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:production_system_online/app/config/app_router.dart';
import 'package:production_system_online/app/state/app_session_controller.dart';
import 'package:production_system_online/app/theme/app_theme.dart';
import 'package:production_system_online/app/widgets/branded_loading_indicator.dart';
import 'package:production_system_online/core/rbac/route_access_service.dart';
import 'package:production_system_online/dependencies_injection.dart';
import 'package:production_system_online/features/production/0_data/models/production_order_upsert_input.dart';
import 'package:production_system_online/features/production/0_data/models/production_variant_option.dart';
import 'package:production_system_online/features/production/2_presentation/bloc/production_order_form_bloc.dart';
import 'package:production_system_online/features/production/2_presentation/bloc/production_order_form_event.dart';
import 'package:production_system_online/features/production/2_presentation/bloc/production_order_form_state.dart';

class ProductionOrderFormScreenProvider extends StatelessWidget {
  const ProductionOrderFormScreenProvider({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ProductionOrderFormBloc>(
      create: (_) => getIt<ProductionOrderFormBloc>(),
      child: const ProductionOrderFormScreen(),
    );
  }
}

class ProductionOrderFormScreen extends StatefulWidget {
  const ProductionOrderFormScreen({super.key});

  @override
  State<ProductionOrderFormScreen> createState() =>
      _ProductionOrderFormScreenState();
}

class _ProductionOrderFormScreenState extends State<ProductionOrderFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _poNumberController = TextEditingController();
  final TextEditingController _referenceController = TextEditingController();
  final TextEditingController _customerController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _dueDateController = TextEditingController();
  final TextEditingController _productSearchController =
      TextEditingController();
  final FocusNode _productFocusNode = FocusNode();
  final List<_ProductionOrderLineDraft> _lines = <_ProductionOrderLineDraft>[
    _ProductionOrderLineDraft(),
  ];

  String _priority = 'Normal';
  _ProductionProductOption? _selectedProduct;
  String? _lastLoadedWarehouseId;
  bool _isCheckingAccess = false;
  bool _canCreate = false;
  final String _status = 'draft';

  @override
  void dispose() {
    _poNumberController.dispose();
    _referenceController.dispose();
    _customerController.dispose();
    _notesController.dispose();
    _dueDateController.dispose();
    _productSearchController.dispose();
    _productFocusNode.dispose();

    for (final _ProductionOrderLineDraft line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (_lastLoadedWarehouseId != warehouseId) {
      _lastLoadedWarehouseId = warehouseId;
      if (warehouseId != null) {
        _loadCreateAccess(warehouseId);
        context.read<ProductionOrderFormBloc>().add(
          ProductionOrderFormEvent.loadVariants(warehouseId: warehouseId),
        );
      } else {
        _canCreate = false;
      }
    }
  }

  Future<void> _loadCreateAccess(String warehouseId) async {
    setState(() {
      _isCheckingAccess = true;
    });
    final access = await getIt<RouteAccessService>().getAccess(
      route: RouteAccessService.productionOrdersRoute,
      warehouseId: warehouseId,
    );
    if (!mounted || _lastLoadedWarehouseId != warehouseId) {
      return;
    }
    setState(() {
      _canCreate = access.canCreate;
      _isCheckingAccess = false;
    });
    if (!access.canCreate) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.go(AppRoutePaths.productionOrders);
        }
      });
    }
  }

  Future<void> _addLine() async {
    debugPrint(
      '[ProductionOrderCreate][Screen] add line requested '
      'existingLines=${_lines.length}',
    );
    final _ProductionOrderLineDraft nextLine = _ProductionOrderLineDraft();
    setState(() {
      _lines.add(nextLine);
    });
    debugPrint(
      '[ProductionOrderCreate][Screen] line added totalLines=${_lines.length}',
    );
  }

  void _removeLine(_ProductionOrderLineDraft line) {
    if (_lines.length == 1) {
      _showSnackBar('At least one production order line is required.');
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();

    setState(() {
      _lines.remove(line);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      line.dispose();
    });
  }

  Future<void> _pickDueDate() async {
    final DateTime now = DateTime.now();
    final DateTime? selectedDate = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 7)),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
      builder: (BuildContext context, Widget? child) {
        return Theme(data: context.theme, child: child ?? const SizedBox());
      },
    );

    if (selectedDate == null) {
      return;
    }

    _dueDateController.text =
        '${selectedDate.year.toString().padLeft(4, '0')}-'
        '${selectedDate.month.toString().padLeft(2, '0')}-'
        '${selectedDate.day.toString().padLeft(2, '0')}';
  }

  Future<void> _submitDraft() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _showSnackBar('Please complete the required PO details first.');
      return;
    }

    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (!_canCreate) {
      _showSnackBar('You do not have permission to create production orders.');
      return;
    }
    if (warehouseId == null) {
      _showSnackBar(
        'Select a warehouse first before saving a production order.',
      );
      return;
    }

    for (int index = 0; index < _lines.length; index += 1) {
      final _ProductionOrderLineDraft line = _lines[index];
      final String? lineError = line.validateForSubmit();
      if (lineError != null) {
        debugPrint(
          '[ProductionOrderCreate][Screen] invalid line index=$index '
          'selectedVariant=${line.selectedVariant?.variantId} '
          'pendingVariantId=${line.pendingVariantId} '
          'search="${line.productSearchController.text}" '
          'quantity="${line.quantityController.text}" '
          'error=$lineError',
        );
        _showSnackBar('Line ${index + 1}: $lineError');
        return;
      }
    }

    final ProductionOrderUpsertInput input = ProductionOrderUpsertInput(
      warehouseId: warehouseId,
      poNumber: _poNumberController.text.trim(),
      customerReference: _referenceController.text.trim(),
      customerName: _customerController.text.trim(),
      priority: _priority,
      status: _status,
      dueDate: DateTime.parse(_dueDateController.text.trim()),
      notes: _notesController.text.trim(),
      lines: _lines
          .map((_ProductionOrderLineDraft line) => line.toInput())
          .toList(),
    );

    context.read<ProductionOrderFormBloc>().add(
      ProductionOrderFormEvent.submit(input: input),
    );
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  bool _isVariantAlreadyInLines(
    String variantId, {
    _ProductionOrderLineDraft? excludingLine,
  }) {
    return _lines.any((_ProductionOrderLineDraft line) {
      if (identical(line, excludingLine)) {
        return false;
      }
      return line.selectedVariant?.variantId == variantId ||
          line.pendingVariantId == variantId;
    });
  }

  void _handleLineVariantSelected(
    _ProductionOrderLineDraft line,
    ProductionVariantOption option,
  ) {
    if (_isVariantAlreadyInLines(option.variantId, excludingLine: line)) {
      _showSnackBar('This product variant is already added to another line.');
      return;
    }

    setState(() {
      line.applyVariant(option);
    });
  }

  void _handleProductSelected(
    _ProductionProductOption product,
    List<ProductionVariantOption> variantOptions,
  ) {
    final List<ProductionVariantOption> productVariants = variantOptions
        .where((ProductionVariantOption option) {
          return option.productId == product.productId &&
              _fabricKeyForVariant(option) == product.fabricKey &&
              _colorKeyForVariant(option) == product.colorKey;
        })
        .toList(growable: false);
    if (productVariants.isEmpty) {
      _showSnackBar(
        'No variants were found locally for SKU ${product.sku} ${product.filterChipLabel}.',
      );
      return;
    }

    final List<_ProductionOrderLineDraft> oldLines =
        List<_ProductionOrderLineDraft>.of(_lines);
    final List<_ProductionOrderLineDraft> generatedLines =
        <_ProductionOrderLineDraft>[];
    for (final ProductionVariantOption variant in productVariants) {
      generatedLines.add(_ProductionOrderLineDraft()..applyVariant(variant));
    }

    setState(() {
      _selectedProduct = product;
      _productSearchController.text = product.displayLabel;
      _productFocusNode.unfocus();
      _lines
        ..clear()
        ..addAll(generatedLines);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final _ProductionOrderLineDraft line in oldLines) {
        line.dispose();
      }
    });

    _showSnackBar(
      'Added ${productVariants.length} local variants for SKU ${product.sku} ${product.filterChipLabel}.',
    );
  }

  void _clearSelectedProduct({bool keepSearchText = false}) {
    setState(() {
      _selectedProduct = null;
      if (!keepSearchText) {
        _productSearchController.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;

    return BlocConsumer<ProductionOrderFormBloc, ProductionOrderFormState>(
      listener: (BuildContext context, ProductionOrderFormState state) {
        for (final _ProductionOrderLineDraft line in _lines) {
          line.bindOptions(state.variantOptions);
        }

        if (state.submissionError != null) {
          _showSnackBar(state.submissionError!);
        }

        if (state.didSaveSucceed) {
          AppSessionScope.of(context).notifyProductionDataChanged();
          _showSnackBar('Production order created successfully.');
          context.go(AppRoutePaths.productionOrders);
        }
      },
      builder: (BuildContext context, ProductionOrderFormState state) {
        final bool isBusy =
            _isCheckingAccess || state.isLoadingVariants || state.isSaving;

        return SizedBox.expand(
          child: Padding(
            padding: EdgeInsets.all(context.tokens.pagePadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (warehouseId == null)
                  Expanded(
                    child: _InlineProductionOrderState(
                      title: 'Variant Catalog Unavailable',
                      message:
                          'Select a warehouse before creating production orders.',
                      actionLabel: 'Back',
                      onAction: () =>
                          context.go(AppRoutePaths.productionOrders),
                    ),
                  )
                else if (isBusy)
                  const Expanded(
                    child: Center(child: BrandedLoadingIndicator()),
                  )
                else if (state.variantLoadError != null)
                  Expanded(
                    child: _InlineProductionOrderState(
                      title: 'Variant Catalog Unavailable',
                      message: state.variantLoadError!,
                      actionLabel: 'Retry',
                      onAction: () {
                        context.read<ProductionOrderFormBloc>().add(
                          ProductionOrderFormEvent.loadVariants(
                            warehouseId: warehouseId,
                          ),
                        );
                      },
                    ),
                  )
                else
                  Expanded(
                    child: DefaultTabController(
                      length: 2,
                      child: LayoutBuilder(
                        builder: (BuildContext context, BoxConstraints constraints) {
                          final double contentWidth =
                              constraints.maxWidth.isFinite
                              ? math.min(constraints.maxWidth, 1180)
                              : 1180;

                          return Align(
                            alignment: Alignment.topCenter,
                            child: SizedBox(
                              width: contentWidth,
                              height: constraints.maxHeight,
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  children: <Widget>[
                                    Expanded(
                                      child: Column(
                                        children: <Widget>[
                                          _PoFormOverviewCard(
                                            title: 'Create Production Order',
                                            onBack: () => context.go(
                                              AppRoutePaths.productionOrders,
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          Container(
                                            decoration: BoxDecoration(
                                              color: context.shellPanelColor,
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              border: Border.all(
                                                color: context.shellBorderColor,
                                              ),
                                            ),
                                            padding: const EdgeInsets.all(4),
                                            child: TabBar(
                                              tabAlignment: TabAlignment.fill,
                                              dividerColor: Colors.transparent,
                                              indicatorSize:
                                                  TabBarIndicatorSize.tab,
                                              indicator: BoxDecoration(
                                                color: context
                                                    .shellPanelMutedColor,
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              labelColor:
                                                  context.shellPrimaryTextColor,
                                              unselectedLabelColor:
                                                  context.shellMutedTextColor,
                                              tabs: const <Widget>[
                                                Tab(text: 'Details'),
                                                Tab(text: 'Lines'),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          Expanded(
                                            child: TabBarView(
                                              children: <Widget>[
                                                _PoDetailsCard(
                                                  expandChild: true,
                                                  poNumberController:
                                                      _poNumberController,
                                                  referenceController:
                                                      _referenceController,
                                                  customerController:
                                                      _customerController,
                                                  notesController:
                                                      _notesController,
                                                  dueDateController:
                                                      _dueDateController,
                                                  priority: _priority,
                                                  onPriorityChanged:
                                                      (String? value) {
                                                        if (value == null) {
                                                          return;
                                                        }
                                                        setState(() {
                                                          _priority = value;
                                                        });
                                                      },
                                                  onPickDueDate: _pickDueDate,
                                                ),
                                                _PoLinesCard(
                                                  expandChild: true,
                                                  lines: _lines,
                                                  variantOptions:
                                                      state.variantOptions,
                                                  selectedProduct:
                                                      _selectedProduct,
                                                  productSearchController:
                                                      _productSearchController,
                                                  productFocusNode:
                                                      _productFocusNode,
                                                  isLoadingVariants:
                                                      state.isLoadingVariants,
                                                  variantLoadError:
                                                      state.variantLoadError,
                                                  onRetryLoadVariants: () async {
                                                    context
                                                        .read<
                                                          ProductionOrderFormBloc
                                                        >()
                                                        .add(
                                                          ProductionOrderFormEvent.loadVariants(
                                                            warehouseId:
                                                                warehouseId,
                                                          ),
                                                        );
                                                  },
                                                  onAddLine: _addLine,
                                                  onProductSelected:
                                                      (
                                                        _ProductionProductOption
                                                        product,
                                                      ) {
                                                        _handleProductSelected(
                                                          product,
                                                          state.variantOptions,
                                                        );
                                                      },
                                                  onClearSelectedProduct:
                                                      (bool keepSearchText) =>
                                                          _clearSelectedProduct(
                                                            keepSearchText:
                                                                keepSearchText,
                                                          ),
                                                  onVariantSelected:
                                                      _handleLineVariantSelected,
                                                  onRemoveLine: _removeLine,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: <Widget>[
                                        FilledButton.tonalIcon(
                                          onPressed: _submitDraft,
                                          icon: const Icon(
                                            Icons.post_add_rounded,
                                          ),
                                          label: const Text('Create PO'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _InlineProductionOrderState extends StatelessWidget {
  const _InlineProductionOrderState({
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 520),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: context.shellPanelColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.shellBorderColor),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              title,
              style: context.theme.textTheme.titleLarge?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: context.theme.textTheme.bodyMedium?.copyWith(
                color: context.shellMutedTextColor,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            FilledButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}

class _PoFormOverviewCard extends StatelessWidget {
  const _PoFormOverviewCard({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      expandChild: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              _CompactActionButton(
                onPressed: onBack,
                icon: Icons.arrow_back_rounded,
                label: 'Back',
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: context.theme.textTheme.headlineSmall?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompactActionButton extends StatelessWidget {
  const _CompactActionButton({
    required this.onPressed,
    required this.icon,
    required this.label,
  });

  final VoidCallback onPressed;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

class _PoDetailsCard extends StatelessWidget {
  const _PoDetailsCard({
    required this.expandChild,
    required this.poNumberController,
    required this.referenceController,
    required this.customerController,
    required this.notesController,
    required this.dueDateController,
    required this.priority,
    required this.onPriorityChanged,
    required this.onPickDueDate,
  });

  final bool expandChild;
  final TextEditingController poNumberController;
  final TextEditingController referenceController;
  final TextEditingController customerController;
  final TextEditingController notesController;
  final TextEditingController dueDateController;
  final String priority;
  final ValueChanged<String?> onPriorityChanged;
  final VoidCallback onPickDueDate;

  @override
  Widget build(BuildContext context) {
    final List<Widget> detailFields = <Widget>[
      _SectionLabel(label: 'Order header'),
      const SizedBox(height: 12),
      _AppTextField(
        controller: poNumberController,
        label: 'PO Number',
        hintText: 'PO-2026-0414-001',
        validator: _requiredField('Enter the PO number.'),
      ),
      const SizedBox(height: 12),
      _AppTextField(
        controller: referenceController,
        label: 'Sales / Customer Reference',
        hintText: 'SO-88421',
      ),
      const SizedBox(height: 12),
      _AppTextField(
        controller: customerController,
        label: 'Customer',
        hintText: 'Uniform Team Manila',
        validator: _requiredField('Enter the customer or account name.'),
      ),
      const SizedBox(height: 16),
      _SectionLabel(label: 'Planning'),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: priority,
        items: const <String>['Low', 'Normal', 'High', 'Urgent']
            .map(
              (String value) =>
                  DropdownMenuItem<String>(value: value, child: Text(value)),
            )
            .toList(),
        onChanged: onPriorityChanged,
        decoration: _inputDecoration(context, 'Priority'),
      ),
      const SizedBox(height: 12),
      TextFormField(
        controller: dueDateController,
        readOnly: true,
        decoration: _inputDecoration(context, 'Due Date').copyWith(
          hintText: 'Select due date',
          suffixIcon: IconButton(
            onPressed: onPickDueDate,
            icon: const Icon(Icons.calendar_month_rounded),
          ),
        ),
        validator: _requiredField('Select the due date.'),
        onTap: onPickDueDate,
      ),
      const SizedBox(height: 12),
      _AppTextField(
        controller: notesController,
        label: 'Production Notes',
        hintText: 'Any cutting, fabric, print, or packing notes.',
        maxLines: 4,
      ),
    ];

    return _CardShell(
      expandChild: expandChild,
      child: expandChild
          ? ListView(children: detailFields)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: detailFields,
            ),
    );
  }
}

class _PoLinesCard extends StatelessWidget {
  const _PoLinesCard({
    required this.expandChild,
    required this.lines,
    required this.variantOptions,
    required this.selectedProduct,
    required this.productSearchController,
    required this.productFocusNode,
    required this.isLoadingVariants,
    required this.variantLoadError,
    required this.onRetryLoadVariants,
    required this.onAddLine,
    required this.onProductSelected,
    required this.onClearSelectedProduct,
    required this.onVariantSelected,
    required this.onRemoveLine,
  });

  final bool expandChild;
  final List<_ProductionOrderLineDraft> lines;
  final List<ProductionVariantOption> variantOptions;
  final _ProductionProductOption? selectedProduct;
  final TextEditingController productSearchController;
  final FocusNode productFocusNode;
  final bool isLoadingVariants;
  final String? variantLoadError;
  final Future<void> Function() onRetryLoadVariants;
  final Future<void> Function() onAddLine;
  final ValueChanged<_ProductionProductOption> onProductSelected;
  final ValueChanged<bool> onClearSelectedProduct;
  final void Function(
    _ProductionOrderLineDraft line,
    ProductionVariantOption option,
  )
  onVariantSelected;
  final ValueChanged<_ProductionOrderLineDraft> onRemoveLine;

  @override
  Widget build(BuildContext context) {
    final List<_ProductionProductOption> productOptions =
        _ProductionProductOption.fromVariants(variantOptions);

    return _CardShell(
      expandChild: expandChild,
      child: SizedBox(
        height: expandChild ? null : 440,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _SectionLabel(label: 'Product'),
            const SizedBox(height: 12),
            _ProductAutocompleteField(
              selectedProduct: selectedProduct,
              productSearchController: productSearchController,
              productFocusNode: productFocusNode,
              productOptions: productOptions,
              onSelected: onProductSelected,
              onClearSelectedProduct: onClearSelectedProduct,
            ),
            const SizedBox(height: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  selectedProduct == null
                      ? 'Search by SKU first. Selecting a header SKU loads only variants with the same product, fabric type, and color.'
                      : '${selectedProduct!.variantCount} local variants loaded for SKU ${selectedProduct!.sku} ${selectedProduct!.filterChipLabel}.',
                  style: context.theme.textTheme.bodySmall?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: isLoadingVariants ? null : onAddLine,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add Line'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Variants',
                style: context.theme.textTheme.titleSmall?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (isLoadingVariants)
              const Expanded(child: Center(child: BrandedLoadingIndicator()))
            else
              Expanded(
                child: Column(
                  children: <Widget>[
                    if (variantLoadError != null) ...<Widget>[
                      _InlineStateCard(
                        title: 'Variant Search Unavailable',
                        message: variantLoadError!,
                        actionLabel: 'Retry',
                        onAction: onRetryLoadVariants,
                      ),
                      const SizedBox(height: 12),
                    ] else if (variantOptions.isEmpty) ...<Widget>[
                      const _InlineStateCard(
                        title: 'No Variants Yet',
                        message:
                            'Create product variants in Inventory first so PO lines can search from them.',
                      ),
                      const SizedBox(height: 12),
                    ],
                    Expanded(
                      child: ListView.separated(
                        itemCount: lines.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (BuildContext context, int index) {
                          final _ProductionOrderLineDraft line = lines[index];
                          final Set<String> takenVariantIds = lines
                              .where((_ProductionOrderLineDraft otherLine) {
                                return !identical(otherLine, line);
                              })
                              .map((_ProductionOrderLineDraft otherLine) {
                                return otherLine.selectedVariant?.variantId ??
                                    otherLine.pendingVariantId;
                              })
                              .whereType<String>()
                              .toSet();
                          return _PoLineEditor(
                            key: ValueKey<_ProductionOrderLineDraft>(line),
                            index: index,
                            line: line,
                            takenVariantIds: takenVariantIds,
                            variantOptions: variantOptions,
                            onVariantSelected: onVariantSelected,
                            onRemove: () => onRemoveLine(line),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PoLineEditor extends StatelessWidget {
  const _PoLineEditor({
    super.key,
    required this.index,
    required this.line,
    required this.takenVariantIds,
    required this.variantOptions,
    required this.onVariantSelected,
    required this.onRemove,
  });

  final int index;
  final _ProductionOrderLineDraft line;
  final Set<String> takenVariantIds;
  final List<ProductionVariantOption> variantOptions;
  final void Function(_ProductionOrderLineDraft, ProductionVariantOption)
  onVariantSelected;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'Line ${index + 1}',
                style: context.theme.textTheme.titleMedium?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: onRemove,
                tooltip: 'Remove line',
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _VariantAutocompleteField(
            key: ValueKey<_ProductionOrderLineDraft>(line),
            line: line,
            takenVariantIds: takenVariantIds,
            options: variantOptions,
            onSelected: (ProductionVariantOption option) =>
                onVariantSelected(line, option),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _AppTextField(
                  controller: line.colorController,
                  label: 'Color',
                  hintText: 'Navy',
                  readOnly: true,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _AppTextField(
                  controller: line.sizeController,
                  label: 'Size',
                  hintText: 'L',
                  readOnly: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _AppTextField(
            controller: line.quantityController,
            label: 'Quantity',
            hintText: '500',
            keyboardType: TextInputType.number,
            validator: (String? value) {
              final String trimmed = value?.trim() ?? '';
              if (trimmed.isEmpty) {
                return 'Enter the quantity.';
              }
              final int? parsed = int.tryParse(trimmed);
              if (parsed == null || parsed <= 0) {
                return 'Quantity must be greater than 0.';
              }
              return null;
            },
          ),
        ],
      ),
    );
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({required this.expandChild, required this.child});

  final bool expandChild;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.shellBorderColor),
      ),
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: context.theme.textTheme.labelLarge?.copyWith(
        color: context.shellSoftTextColor,
      ),
    );
  }
}

class _AppTextField extends StatelessWidget {
  const _AppTextField({
    required this.controller,
    required this.label,
    required this.hintText,
    this.validator,
    this.maxLines = 1,
    this.keyboardType,
    this.readOnly = false,
  });

  final TextEditingController controller;
  final String label;
  final String hintText;
  final String? Function(String? value)? validator;
  final int maxLines;
  final TextInputType? keyboardType;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      validator: validator,
      keyboardType: keyboardType,
      readOnly: readOnly,
      decoration: _inputDecoration(context, label).copyWith(hintText: hintText),
    );
  }
}

class _ProductAutocompleteField extends StatelessWidget {
  const _ProductAutocompleteField({
    required this.selectedProduct,
    required this.productSearchController,
    required this.productFocusNode,
    required this.productOptions,
    required this.onSelected,
    required this.onClearSelectedProduct,
  });

  final _ProductionProductOption? selectedProduct;
  final TextEditingController productSearchController;
  final FocusNode productFocusNode;
  final List<_ProductionProductOption> productOptions;
  final ValueChanged<_ProductionProductOption> onSelected;
  final ValueChanged<bool> onClearSelectedProduct;

  @override
  Widget build(BuildContext context) {
    return Autocomplete<_ProductionProductOption>(
      textEditingController: productSearchController,
      focusNode: productFocusNode,
      displayStringForOption: (_ProductionProductOption option) =>
          option.displayLabel,
      optionsBuilder: (TextEditingValue textEditingValue) {
        final String query = textEditingValue.text.trim().toLowerCase();
        if (query.isEmpty) {
          return productOptions.take(8);
        }

        return productOptions
            .where(
              (_ProductionProductOption option) =>
                  option.searchIndex.contains(query),
            )
            .take(8);
      },
      onSelected: onSelected,
      fieldViewBuilder:
          (
            BuildContext context,
            TextEditingController textEditingController,
            FocusNode focusNode,
            VoidCallback onFieldSubmitted,
          ) {
            return TextFormField(
              controller: textEditingController,
              focusNode: focusNode,
              decoration: _inputDecoration(context, 'Header SKU').copyWith(
                hintText: 'Search SKU, product, fabric, color, or size',
                suffixIcon: selectedProduct == null
                    ? const Icon(Icons.search_rounded)
                    : IconButton(
                        onPressed: () => onClearSelectedProduct(false),
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
              onChanged: (String value) {
                if (selectedProduct != null &&
                    value != selectedProduct!.displayLabel) {
                  onClearSelectedProduct(true);
                }
              },
            );
          },
      optionsViewBuilder:
          (
            BuildContext context,
            AutocompleteOnSelected<_ProductionProductOption> onSelected,
            Iterable<_ProductionProductOption> options,
          ) {
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(18),
                color: context.shellPanelColor,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 620,
                    maxHeight: 320,
                  ),
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: options.length,
                    itemBuilder: (BuildContext context, int index) {
                      final _ProductionProductOption option = options.elementAt(
                        index,
                      );
                      return InkWell(
                        onTap: () => onSelected(option),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                option.displayLabel,
                                style: context.theme.textTheme.bodyLarge
                                    ?.copyWith(
                                      color: context.shellPrimaryTextColor,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                option.helperLabel,
                                style: context.theme.textTheme.bodySmall
                                    ?.copyWith(
                                      color: context.shellMutedTextColor,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            );
          },
    );
  }
}

class _VariantAutocompleteField extends StatelessWidget {
  const _VariantAutocompleteField({
    super.key,
    required this.line,
    required this.takenVariantIds,
    required this.options,
    required this.onSelected,
  });

  final _ProductionOrderLineDraft line;
  final Set<String> takenVariantIds;
  final List<ProductionVariantOption> options;
  final ValueChanged<ProductionVariantOption> onSelected;

  @override
  Widget build(BuildContext context) {
    return Autocomplete<ProductionVariantOption>(
      key: ValueKey<_ProductionOrderLineDraft>(line),
      textEditingController: line.productSearchController,
      focusNode: line.productFocusNode,
      displayStringForOption: (ProductionVariantOption option) =>
          option.displayLabel,
      optionsBuilder: (TextEditingValue textEditingValue) {
        final String query = textEditingValue.text.trim().toLowerCase();
        final Iterable<ProductionVariantOption> availableOptions = options
            .where((ProductionVariantOption option) {
              return !takenVariantIds.contains(option.variantId);
            });
        if (query.isEmpty) {
          return availableOptions.take(8);
        }

        return availableOptions
            .where(
              (ProductionVariantOption option) =>
                  option.searchIndex.contains(query),
            )
            .take(8);
      },
      onSelected: onSelected,
      fieldViewBuilder:
          (
            BuildContext context,
            TextEditingController textEditingController,
            FocusNode focusNode,
            VoidCallback onFieldSubmitted,
          ) {
            return TextFormField(
              controller: textEditingController,
              focusNode: focusNode,
              decoration: _inputDecoration(context, 'Product Variant').copyWith(
                hintText: 'Search by product, SKU, color, or size',
                suffixIcon: line.selectedVariant == null
                    ? const Icon(Icons.search_rounded)
                    : IconButton(
                        onPressed: () {
                          textEditingController.clear();
                          line.clearVariantSelection();
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
              validator: (_) {
                if (line.selectedVariant == null) {
                  return 'Select a product variant for this line.';
                }
                return null;
              },
              onChanged: (String value) {
                if (line.selectedVariant != null &&
                    value != line.selectedVariant!.displayLabel) {
                  line.clearVariantSelection(keepSearchText: true);
                }
              },
            );
          },
      optionsViewBuilder:
          (
            BuildContext context,
            AutocompleteOnSelected<ProductionVariantOption> onSelected,
            Iterable<ProductionVariantOption> options,
          ) {
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(18),
                color: context.shellPanelColor,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 560,
                    maxHeight: 280,
                  ),
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: options.length,
                    itemBuilder: (BuildContext context, int index) {
                      final ProductionVariantOption option = options.elementAt(
                        index,
                      );
                      return InkWell(
                        onTap: () => onSelected(option),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                option.displayLabel,
                                style: context.theme.textTheme.bodyLarge
                                    ?.copyWith(
                                      color: context.shellPrimaryTextColor,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                option.helperLabel,
                                style: context.theme.textTheme.bodySmall
                                    ?.copyWith(
                                      color: context.shellMutedTextColor,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            );
          },
    );
  }
}

class _InlineStateCard extends StatelessWidget {
  const _InlineStateCard({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final Future<void> Function()? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            title,
            style: context.theme.textTheme.titleMedium?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: context.theme.textTheme.bodyMedium?.copyWith(
              color: context.shellMutedTextColor,
            ),
            textAlign: TextAlign.center,
          ),
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

InputDecoration _inputDecoration(BuildContext context, String label) {
  return InputDecoration(
    labelText: label,
    filled: true,
    fillColor: context.shellCanvasColor,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: context.shellBorderColor),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: context.shellBorderColor),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: context.shellAccentColor),
    ),
  );
}

String? Function(String? value) _requiredField(String message) {
  return (String? value) {
    if ((value?.trim().isEmpty ?? true)) {
      return message;
    }
    return null;
  };
}

class _ProductionProductOption {
  const _ProductionProductOption({
    required this.variantId,
    required this.productId,
    required this.sku,
    required this.code,
    required this.name,
    required this.fabricKey,
    required this.fabricName,
    required this.colorKey,
    required this.color,
    required this.size,
    required this.variantCount,
    required this.searchIndex,
  });

  final String variantId;
  final String productId;
  final String sku;
  final String code;
  final String name;
  final String fabricKey;
  final String? fabricName;
  final String colorKey;
  final String color;
  final String size;
  final int variantCount;
  final String searchIndex;

  String get displayLabel {
    final String base = '$sku • $name';
    final String fabricLabel = _normalizedFabricLabel(fabricName);
    if (fabricLabel.isEmpty) {
      return base;
    }
    return '$base • $fabricLabel';
  }

  String get helperLabel {
    final String fabricLabel = _normalizedFabricLabel(fabricName);
    final String colorLabel = _normalizedColorLabel(color);
    final String variantLabel =
        colorLabel.isEmpty && size.trim().isEmpty
            ? 'Seed variant'
            : 'Seed variant: ${colorLabel.isEmpty ? '-' : colorLabel} / ${size.trim().isEmpty ? '-' : size}';
    if (fabricLabel.isEmpty && colorLabel.isEmpty) {
      return '$variantLabel • $variantCount local variants';
    }
    if (fabricLabel.isEmpty) {
      return '$variantLabel • $variantCount local variants • $colorLabel';
    }
    if (colorLabel.isEmpty) {
      return '$variantLabel • $variantCount local variants • $fabricLabel';
    }
    return '$variantLabel • $variantCount local variants • $fabricLabel • $colorLabel';
  }

  String get filterChipLabel {
    final String fabricLabel = _normalizedFabricLabel(fabricName);
    final String colorLabel = _normalizedColorLabel(color);
    if (fabricLabel.isEmpty && colorLabel.isEmpty) {
      return '';
    }
    if (fabricLabel.isEmpty) {
      return '($colorLabel)';
    }
    if (colorLabel.isEmpty) {
      return '($fabricLabel)';
    }
    return '($fabricLabel • $colorLabel)';
  }

  static List<_ProductionProductOption> fromVariants(
    List<ProductionVariantOption> variants,
  ) {
    final List<_ProductionProductOption> products =
        <_ProductionProductOption>[];
    for (final ProductionVariantOption variant in variants) {
      final int matchingVariantCount = variants.where((
        ProductionVariantOption candidate,
      ) {
        return candidate.productId == variant.productId &&
            _fabricKeyForVariant(candidate) == _fabricKeyForVariant(variant) &&
            _colorKeyForVariant(candidate) == _colorKeyForVariant(variant);
      }).length;
      products.add(
        _ProductionProductOption(
          variantId: variant.variantId,
          productId: variant.productId,
          sku: variant.sku,
          code: variant.productCode,
          name: variant.productName,
          fabricKey: _fabricKeyForVariant(variant),
          fabricName: variant.fabricName,
          colorKey: _colorKeyForVariant(variant),
          color: variant.color,
          size: variant.size,
          variantCount: matchingVariantCount,
          searchIndex:
              '${variant.sku} ${variant.productName} ${variant.productCode} ${variant.fabricName ?? ''} ${variant.color} ${variant.size}'
                  .toLowerCase(),
        ),
      );
    }

    products.sort(
      (_ProductionProductOption a, _ProductionProductOption b) =>
          a.sku.toLowerCase().compareTo(b.sku.toLowerCase()),
    );
    return products;
  }
}

String _fabricKeyForVariant(ProductionVariantOption variant) {
  final String? fabricTypeId = variant.fabricTypeId?.trim();
  if (fabricTypeId != null && fabricTypeId.isNotEmpty) {
    return 'fabric-type:$fabricTypeId';
  }

  final String fabricName = _normalizedFabricLabel(variant.fabricName);
  if (fabricName.isNotEmpty) {
    return 'fabric-name:${fabricName.toLowerCase()}';
  }

  return 'fabric:none';
}

String _colorKeyForVariant(ProductionVariantOption variant) {
  final String color = _normalizedColorLabel(variant.color);
  if (color.isNotEmpty) {
    return 'color:${color.toLowerCase()}';
  }
  return 'color:none';
}

String _normalizedFabricLabel(String? value) {
  return value?.trim() ?? '';
}

String _normalizedColorLabel(String value) {
  return value.trim();
}

class _ProductionOrderLineDraft {
  _ProductionOrderLineDraft()
    : productSearchController = TextEditingController(),
      productFocusNode = FocusNode(),
      colorController = TextEditingController(),
      sizeController = TextEditingController(),
      quantityController = TextEditingController();

  final TextEditingController productSearchController;
  final FocusNode productFocusNode;
  final TextEditingController colorController;
  final TextEditingController sizeController;
  final TextEditingController quantityController;
  ProductionVariantOption? selectedVariant;
  String? pendingVariantId;

  void bindOptions(List<ProductionVariantOption> options) {
    if (selectedVariant == null && pendingVariantId == null) {
      return;
    }

    final String targetVariantId =
        selectedVariant?.variantId ?? pendingVariantId!;

    final ProductionVariantOption? refreshed = options
        .where((ProductionVariantOption option) {
          return option.variantId == targetVariantId;
        })
        .cast<ProductionVariantOption?>()
        .firstWhere(
          (ProductionVariantOption? option) => option != null,
          orElse: () => null,
        );

    if (refreshed == null) {
      clearVariantSelection();
      return;
    }

    selectedVariant = refreshed;
    pendingVariantId = null;
    productSearchController.text = refreshed.displayLabel;
    colorController.text = refreshed.color;
    sizeController.text = refreshed.size;
  }

  void applyVariant(ProductionVariantOption option) {
    selectedVariant = option;
    pendingVariantId = null;
    productSearchController.text = option.displayLabel;
    colorController.text = option.color;
    sizeController.text = option.size;
    productFocusNode.unfocus();
  }

  void clearVariantSelection({bool keepSearchText = false}) {
    selectedVariant = null;
    pendingVariantId = null;
    if (!keepSearchText) {
      productSearchController.clear();
    }
    colorController.clear();
    sizeController.clear();
  }

  void dispose() {
    productSearchController.dispose();
    productFocusNode.dispose();
    colorController.dispose();
    sizeController.dispose();
    quantityController.dispose();
  }

  ProductionOrderLineUpsertInput toInput() {
    return ProductionOrderLineUpsertInput(
      productVariantId: selectedVariant!.variantId,
      quantity: int.parse(quantityController.text.trim()),
    );
  }

  String? validateForSubmit() {
    if (selectedVariant == null) {
      return 'Select a product variant.';
    }
    final int? quantity = int.tryParse(quantityController.text.trim());
    if (quantity == null || quantity <= 0) {
      return 'Enter a valid quantity.';
    }
    return null;
  }
}
