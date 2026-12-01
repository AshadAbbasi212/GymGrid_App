import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/common_models.dart';
import '../../../data/models/operations_models.dart';

class MemberShopTab extends StatefulWidget {
  const MemberShopTab({super.key});

  @override
  State<MemberShopTab> createState() => _MemberShopTabState();
}

class _MemberShopTabState extends State<MemberShopTab> {
  bool _loading = true;
  bool _showOrders = false;
  String? _category;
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
    final repo = AppScope.of(context).memberRepository;
    try {
      final results = await Future.wait([
        repo.listShopProducts(category: _category),
        repo.listMyOrders(),
      ]);
      if (!mounted) return;
      setState(() {
        _products = (results[0] as PaginatedResponse<StoreProductModel>).items;
        _orders = (results[1] as PaginatedResponse<StoreOrderModel>).items;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _buyProduct(StoreProductModel product) async {
    int qty = 1;
    String method = 'card';
    final bought = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final c = ctx.volt;
          final total = product.price * qty;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(product.name, style: VoltTypography.h2(c)),
                const SizedBox(height: 4),
                Text(
                  '${formatMoney(product.price, product.gymCurrency)} each · ${product.stockQuantity} in stock',
                  style: VoltTypography.caption(c),
                ),
                const SizedBox(height: 14),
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
                        Text('$qty', style: VoltTypography.tabular(VoltTypography.title(c))),
                        IconButton(
                          tooltip: 'Increase quantity',
                          onPressed: qty < product.stockQuantity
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
                    SegmentOption(value: 'card', label: 'Card (Paid)'),
                    SegmentOption(value: 'cash', label: 'Cash Desk'),
                    SegmentOption(value: 'bank', label: 'Bank'),
                  ],
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'Confirm purchase · ${formatMoney(total, product.gymCurrency)}',
                  fullWidth: true,
                  onPressed: () async {
                    try {
                      await AppScope.of(context).memberRepository.placeOrder(
                            productId: product.id,
                            quantity: qty,
                            paymentMethod: method,
                          );
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    } on ApiException catch (e) {
                      if (ctx.mounted) showAppSnack(ctx, e.message, isError: true);
                    }
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
    if (bought == true && mounted) {
      showAppSnack(context, 'Order placed for ${product.name}', withFloatingNav: true);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;

    return VoltScrollBody(
      onRefresh: _load,
      children: [
        SegmentedTabs<bool>(
          selected: _showOrders,
          onChanged: (v) => setState(() => _showOrders = v),
          options: [
            const SegmentOption(value: false, label: 'Catalog'),
            SegmentOption(value: true, label: 'My Orders (${_orders.length})'),
          ],
        ),
        const SizedBox(height: VoltSpacing.gap),
        if (_loading)
          const SkeletonLoader(showHero: false, showGrid: false, rowCount: 4)
        else if (_error != null)
          ErrorBanner(message: _error!, onRetry: _load)
        else if (!_showOrders) ...[
          FilterChipsRow<String?>(
            selected: _category,
            onSelected: (val) {
              setState(() => _category = val);
              _load();
            },
            items: const [
              FilterChipItem(value: null, label: 'All'),
              FilterChipItem(value: 'supplement', label: 'Supplements'),
              FilterChipItem(value: 'drink', label: 'Drinks'),
              FilterChipItem(value: 'snack', label: 'Snacks'),
              FilterChipItem(value: 'gear', label: 'Gear'),
            ],
          ),
          const SizedBox(height: VoltSpacing.gap),
          if (_products.isEmpty)
            const EmptyState(
              icon: Icons.storefront_outlined,
              title: 'No Products Available',
              message: 'Your club has not stocked items in this category yet.',
            )
          else
            ..._products.map((p) {
              final outOfStock = p.stockQuantity <= 0;
              final lowStock = p.stockQuantity > 0 && p.stockQuantity <= 5;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Opacity(
                  opacity: outOfStock ? 0.65 : 1.0,
                  child: VoltCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                                  MetaPill(label: p.category.toUpperCase()),
                                  StatusBadge(
                                    label: outOfStock
                                        ? 'Out of stock'
                                        : (lowStock
                                            ? 'Low (${p.stockQuantity})'
                                            : '${p.stockQuantity} in stock'),
                                    tone: outOfStock
                                        ? BadgeTone.danger
                                        : (lowStock ? BadgeTone.warning : BadgeTone.success),
                                  ),
                                ],
                              ),
                              if (p.description != null && p.description!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(p.description!, style: VoltTypography.caption(c)),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              formatMoney(p.price, p.gymCurrency),
                              style: VoltTypography.tabular(VoltTypography.bodyStrong(c))
                                  .copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 48,
                              child: PrimaryButton(
                                label: outOfStock ? 'Unavailable' : 'Add',
                                size: ButtonSize.medium,
                                onPressed: outOfStock ? null : () => _buyProduct(p),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ] else ...[
          if (_orders.isEmpty)
            const EmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'No Store Orders Yet',
              message: 'Purchase supplements, drinks, or snacks from the catalog.',
            )
          else
            ..._orders.map((o) {
              final tone = o.status == 'paid'
                  ? BadgeTone.success
                  : (o.status == 'cancelled' ? BadgeTone.danger : BadgeTone.warning);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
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
                            Text('${o.quantity}x ${o.productName}', style: VoltTypography.title(c)),
                            const SizedBox(height: 2),
                            Text(
                              '${formatMoney(o.totalAmount, o.gymCurrency)} · ${o.paymentMethod.toUpperCase()} · ${formatDateTime(o.purchasedAt)}',
                              style: VoltTypography.tabular(VoltTypography.caption(c)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge(
                        label: o.status == 'pending' ? 'Pay at Desk' : o.status.toUpperCase(),
                        tone: tone,
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ],
    );
  }

  IconData _iconForCategory(String category) {
    return switch (category) {
      'supplement' => Icons.science_outlined,
      'drink' => Icons.local_drink_outlined,
      'snack' => Icons.cookie_outlined,
      'gear' => Icons.fitness_center_outlined,
      _ => Icons.shopping_bag_outlined,
    };
  }
}
