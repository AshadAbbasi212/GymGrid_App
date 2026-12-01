import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/common_models.dart';
import '../../../data/models/member_models.dart';
import '../../../data/models/operations_models.dart';

class AdminStoreScreen extends StatefulWidget {
  const AdminStoreScreen({super.key});

  @override
  State<AdminStoreScreen> createState() => _AdminStoreScreenState();
}

class _AdminStoreScreenState extends State<AdminStoreScreen> {
  bool _loading = true;
  bool _showOrders = false;
  String? _error;
  List<StoreProductModel> _products = const [];
  List<StoreOrderModel> _orders = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = AppScope.of(context).adminRepository;
    try {
      final res = await Future.wait([
        repo.listStoreProducts(),
        repo.listStoreOrders(),
      ]);
      if (!mounted) return;
      setState(() {
        _products = (res[0] as PaginatedResponse<StoreProductModel>).items;
        _orders = (res[1] as PaginatedResponse<StoreOrderModel>).items;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addProduct() async {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final stockCtrl = TextEditingController(text: '20');
    final descCtrl = TextEditingController();
    String category = 'supplement';

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Add Retail Product', style: VoltTypography.h2(ctx.volt)),
                const SizedBox(height: 12),
                VoltTextField(controller: nameCtrl, label: 'Product Name'),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: const [
                    DropdownMenuItem(value: 'supplement', child: Text('Supplement')),
                    DropdownMenuItem(value: 'drink', child: Text('Drink')),
                    DropdownMenuItem(value: 'snack', child: Text('Snack')),
                    DropdownMenuItem(value: 'gear', child: Text('Gear')),
                    DropdownMenuItem(value: 'other', child: Text('Other')),
                  ],
                  onChanged: (v) => setModal(() => category = v ?? 'supplement'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: VoltTextField(
                        controller: priceCtrl,
                        label: 'Price',
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: VoltTextField(
                        controller: stockCtrl,
                        label: 'Initial Stock',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                VoltTextField(controller: descCtrl, label: 'Description (optional)'),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'Save Product',
                  fullWidth: true,
                  onPressed: () async {
                    final price = double.tryParse(priceCtrl.text);
                    final stock = int.tryParse(stockCtrl.text) ?? 0;
                    if (nameCtrl.text.trim().length < 2 || price == null) {
                      if (ctx.mounted) {
                        showAppSnack(
                          ctx,
                          'Enter a product name (min 2 chars) and valid price.',
                          isError: true,
                        );
                      }
                      return;
                    }
                    try {
                      await AppScope.of(context).adminRepository.createStoreProduct(
                            name: nameCtrl.text,
                            category: category,
                            price: price,
                            stockQuantity: stock,
                            description: descCtrl.text,
                          );
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    } on ApiException catch (e) {
                      if (ctx.mounted) showAppSnack(ctx, e.message, isError: true);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok == true) await _load();
  }

  Future<void> _recordPosSale() async {
    final repo = AppScope.of(context).adminRepository;
    final available = _products.where((p) => p.stockQuantity > 0).toList();
    if (available.isEmpty) {
      showAppSnack(context, 'No in-stock products to sell.', isError: true);
      return;
    }

    int productId = available.first.id;
    int? memberId;
    int qty = 1;
    String method = 'cash';
    String status = 'paid';

    List<MemberModel> members = [];
    try {
      final res = await repo.listMembers(pageSize: 50);
      members = res.items;
    } catch (_) {}

    if (!mounted) return;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final c = ctx.volt;
          final chosen = available.firstWhere((p) => p.id == productId, orElse: () => available.first);
          final total = chosen.price * qty;

          return Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Front Desk POS Sale', style: VoltTypography.h2(c)),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: productId,
                    decoration: const InputDecoration(labelText: 'Product'),
                    items: available
                        .map(
                          (p) => DropdownMenuItem(
                            value: p.id,
                            child: Text(' ()'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setModal(() {
                      productId = v ?? productId;
                      qty = 1;
                    }),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    initialValue: memberId,
                    decoration: const InputDecoration(labelText: 'Customer'),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('Walk-in Customer')),
                      ...members.map(
                        (m) => DropdownMenuItem<int?>(value: m.id, child: Text(m.fullName)),
                      ),
                    ],
                    onChanged: (v) => setModal(() => memberId = v),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Quantity', style: VoltTypography.bodyStrong(c)),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Decrease quantity',
                            onPressed: qty > 1 ? () => setModal(() => qty -= 1) : null,
                            icon: const Icon(Icons.remove_circle_outline_rounded),
                          ),
                          Text('', style: VoltTypography.tabular(VoltTypography.title(c))),
                          IconButton(
                            tooltip: 'Increase quantity',
                            onPressed: qty < chosen.stockQuantity
                                ? () => setModal(() => qty += 1)
                                : null,
                            icon: const Icon(Icons.add_circle_outline_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SegmentedTabs<String>(
                    selected: method,
                    onChanged: (v) => setModal(() => method = v),
                    options: const [
                      SegmentOption(value: 'cash', label: 'Cash'),
                      SegmentOption(value: 'card', label: 'Card'),
                      SegmentOption(value: 'bank', label: 'Bank'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SegmentedTabs<String>(
                    selected: status,
                    onChanged: (v) => setModal(() => status = v),
                    options: const [
                      SegmentOption(value: 'paid', label: 'Paid'),
                      SegmentOption(value: 'pending', label: 'Pending'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: 'Record sale · ${formatMoney(total, chosen.gymCurrency)}',
                    fullWidth: true,
                    onPressed: () async {
                      try {
                        await AppScope.of(context).adminRepository.createStoreOrder(
                              productId: productId,
                              quantity: qty,
                              memberId: memberId,
                              paymentMethod: method,
                              status: status,
                            );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } on ApiException catch (e) {
                        if (ctx.mounted) showAppSnack(ctx, e.message, isError: true);
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (ok == true) await _load();
  }

  Future<void> _quickRestock(StoreProductModel p, int delta) async {
    final repo = AppScope.of(context).adminRepository;
    final prev = p.stockQuantity;
    await repo.updateStoreProduct(p.id, stockQuantity: prev + delta);
    if (mounted) {
      showAppSnack(
        context,
        'Added + to ',
        actionLabel: 'Undo',
        onAction: () async {
          await repo.updateStoreProduct(p.id, stockQuantity: prev);
          if (mounted) await _load();
        },
      );
    }
    await _load();
  }

  Future<void> _customRestockSheet(StoreProductModel p) async {
    int delta = 10;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final c = ctx.volt;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Restock ', style: VoltTypography.h2(c)),
                Text('Current stock: ', style: VoltTypography.caption(c)),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Decrease amount',
                      onPressed: delta > 1 ? () => setModal(() => delta -= 1) : null,
                      icon: const Icon(Icons.remove_circle_outline_rounded),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text('+', style: VoltTypography.statNumber(c)),
                    ),
                    IconButton(
                      tooltip: 'Increase amount',
                      onPressed: () => setModal(() => delta += 1),
                      icon: const Icon(Icons.add_circle_outline_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'Apply Restock (+)',
                  fullWidth: true,
                  onPressed: () => Navigator.pop(ctx, true),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (ok == true) await _quickRestock(p, delta);
  }

  IconData _iconForCategory(String cat) {
    return switch (cat.toLowerCase()) {
      'supplement' => Icons.medication_outlined,
      'drink' => Icons.local_drink_outlined,
      'snack' => Icons.fastfood_outlined,
      'gear' => Icons.fitness_center_rounded,
      _ => Icons.storefront_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;

    return VoltScaffold(
      appBar: const VoltAppBar(title: 'Club Store & POS'),
      body: VoltScrollBody(
        onRefresh: _load,
        children: [
          IdentityCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Counter POS & Retail Catalog',
                  style: VoltTypography.h2(c, color: c.onIdentityCard),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ring up sales for walk-ins or members, track inventory, and restock products.',
                  style: VoltTypography.caption(c, color: c.onIdentityMuted),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: c.accent,
                          foregroundColor: c.onAccent,
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                        ),
                        onPressed: _recordPosSale,
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.point_of_sale_outlined, size: 18),
                              SizedBox(width: 6),
                              Text('Record Sale', maxLines: 1, softWrap: false),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.onIdentityCard,
                          side: BorderSide(color: c.onIdentityCard.withValues(alpha: 0.45)),
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                        ),
                        onPressed: _addProduct,
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add_rounded, size: 18),
                              SizedBox(width: 6),
                              Text('Add Product', maxLines: 1, softWrap: false),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: VoltSpacing.gap),
          SegmentedTabs<bool>(
            selected: _showOrders,
            onChanged: (v) => setState(() => _showOrders = v),
            options: [
              SegmentOption(value: false, label: 'Catalog ()'),
              SegmentOption(value: true, label: 'POS Orders ()'),
            ],
          ),
          const SizedBox(height: VoltSpacing.gap),
          if (_loading)
            const SkeletonLoader(showHero: false, showGrid: false, rowCount: 3)
          else if (_error != null)
            ErrorBanner(message: _error!, onRetry: _load)
          else if (!_showOrders) ...[
            if (_products.isEmpty)
              EmptyState(
                icon: Icons.storefront_outlined,
                title: 'Empty Store Catalog',
                message: 'Add supplements, hydration drinks, or snacks.',
                actionLabel: 'Add Product',
                onAction: _addProduct,
              )
            else
              ..._products.map((p) {
                final outOfStock = p.stockQuantity <= 0;
                final lowStock = p.stockQuantity > 0 && p.stockQuantity <= 5;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: VoltCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        MonogramAvatar(label: p.category, icon: _iconForCategory(p.category)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.name, style: VoltTypography.title(c)),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  MetaPill(label: formatMoney(p.price, p.gymCurrency)),
                                  StatusBadge(
                                    label: outOfStock
                                        ? 'Out of stock'
                                        : (lowStock
                                            ? 'Low ()'
                                            : 'Stock: '),
                                    tone: outOfStock
                                        ? BadgeTone.danger
                                        : (lowStock ? BadgeTone.warning : BadgeTone.success),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          onPressed: () => _customRestockSheet(p),
                          child: const Text('Restock'),
                        ),
                        const SizedBox(width: 4),
                        OverflowMenuButton(
                          tooltip: 'Actions for ',
                          items: [
                            OverflowMenuItem(
                              label: 'Quick +5 Units',
                              icon: Icons.exposure_plus_1_outlined,
                              onTap: () => _quickRestock(p, 5),
                            ),
                            OverflowMenuItem(
                              label: 'Quick +10 Units',
                              icon: Icons.exposure_plus_2_outlined,
                              onTap: () => _quickRestock(p, 10),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ] else ...[
            if (_orders.isEmpty)
              const EmptyState(
                icon: Icons.receipt_outlined,
                title: 'No Store Orders',
                message: 'Counter POS sales and member purchases appear here.',
              )
            else
              ..._orders.map(
                (o) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: VoltCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        const MonogramAvatar(label: 'O', icon: Icons.shopping_bag_outlined),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(o.productName, style: VoltTypography.bodyStrong(c)),
                              const SizedBox(height: 2),
                              Text(
                                ' · Qty  · ',
                                style: VoltTypography.caption(c),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              formatMoney(o.totalAmount, o.gymCurrency),
                              style: VoltTypography.tabular(VoltTypography.bodyStrong(c)),
                            ),
                            const SizedBox(height: 4),
                            StatusBadge(
                              label: o.status.toUpperCase(),
                              tone: o.status == 'paid' ? BadgeTone.success : BadgeTone.warning,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
          const SizedBox(height: VoltSpacing.lg),
        ],
      ),
    );
  }
}
