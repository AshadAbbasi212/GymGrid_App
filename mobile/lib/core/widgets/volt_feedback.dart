import 'package:material_ui/material_ui.dart';

import '../../core/constants/currencies.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/operations_models.dart';
import '../theme/volt_colors.dart';
import '../theme/volt_typography.dart';
import 'volt_containers.dart';
import 'volt_controls.dart';

void showAppSnack(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  bool isError = false,
  bool withFloatingNav = false,
}) {
  final c = context.volt;
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 4),
        backgroundColor: isError ? c.dangerSolid : c.identityCard,
        behavior: SnackBarBehavior.fixed,
        content: Text(
          message,
          style: VoltTypography.body(c, color: Colors.white).copyWith(fontSize: 13),
        ),
        action: (actionLabel != null && onAction != null)
            ? SnackBarAction(
                label: actionLabel,
                textColor: isError ? Colors.white : c.accent,
                onPressed: onAction,
              )
            : null,
      ),
    );
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final c = ctx.volt;
      return AlertDialog(
        backgroundColor: c.surface,
        title: Text(title, style: VoltTypography.h2(c)),
        content: Text(message, style: VoltTypography.body(c)),
        actions: [
          SecondaryButton(
            label: 'Cancel',
            size: ButtonSize.medium,
            onPressed: () => Navigator.pop(ctx, false),
          ),
          if (destructive)
            DangerButton(
              label: confirmLabel,
              onPressed: () => Navigator.pop(ctx, true),
            )
          else
            PrimaryButton(
              label: confirmLabel,
              size: ButtonSize.medium,
              onPressed: () => Navigator.pop(ctx, true),
            ),
        ],
      );
    },
  );
  return result ?? false;
}

Future<String?> showCurrencyPickerSheet(
  BuildContext context, {
  required String currentCurrency,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _CurrencyPickerModal(currentCurrency: currentCurrency),
  );
}

class _CurrencyPickerModal extends StatefulWidget {
  const _CurrencyPickerModal({required this.currentCurrency});
  final String currentCurrency;

  @override
  State<_CurrencyPickerModal> createState() => _CurrencyPickerModalState();
}

class _CurrencyPickerModalState extends State<_CurrencyPickerModal> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final filtered = kWorldCurrencies.where((item) {
      final q = _query.trim().toLowerCase();
      if (q.isEmpty) return true;
      return item.code.toLowerCase().contains(q) || item.name.toLowerCase().contains(q);
    }).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Select Club Currency', style: VoltTypography.h2(c)),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search code or name (e.g. USD, PKR, EUR, AED)',
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  controller: scrollController,
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, idx) {
                    final item = filtered[idx];
                    final selected = item.code == widget.currentCurrency.toUpperCase();
                    return ListTile(
                      selected: selected,
                      minTileHeight: 52,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: selected ? c.primary : c.border,
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      tileColor: selected ? c.segmentTrack : c.surface,
                      title: Text(
                        '${item.code} · ${item.name}',
                        style: VoltTypography.bodyStrong(c),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(item.symbol, style: VoltTypography.title(c)),
                          if (selected) ...[
                            const SizedBox(width: 8),
                            Icon(Icons.check_circle_rounded, size: 18, color: c.textPrimary),
                          ],
                        ],
                      ),
                      onTap: () => Navigator.pop(context, item.code),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> showNotificationsSheet(
  BuildContext context, {
  required InAppNotificationsResponse data,
  required Future<void> Function(int? notificationId) onMarkRead,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) {
      final c = ctx.volt;
      return DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Notifications (${data.unreadCount} unread)',
                        style: VoltTypography.h2(c),
                      ),
                    ),
                    if (data.unreadCount > 0)
                      TextButton(
                        onPressed: () async {
                          await onMarkRead(null);
                          if (context.mounted) Navigator.pop(context);
                        },
                        child: const Text('Mark all read'),
                      ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (data.items.isEmpty)
                  const Expanded(
                    child: Center(
                      child: EmptyState(
                        icon: Icons.notifications_none_rounded,
                        title: 'All caught up',
                        message: 'No notifications at the moment.',
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      controller: scrollController,
                      itemCount: data.items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final item = data.items[idx];
                        return VoltCard(
                          backgroundColor: item.isRead ? c.surface : c.segmentTrack,
                          onTap: item.isRead
                              ? null
                              : () async {
                                  await onMarkRead(item.id);
                                  if (context.mounted) Navigator.pop(context);
                                },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(item.title, style: VoltTypography.title(c)),
                                  ),
                                  if (!item.isRead)
                                    const StatusBadge(label: 'New', tone: BadgeTone.volt),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(item.message, style: VoltTypography.caption(c)),
                              const SizedBox(height: 6),
                              Text(
                                formatDateTime(item.sentAt),
                                style: VoltTypography.caption(c),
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
        },
      );
    },
  );
}
