import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';

class ShoppingScreen extends StatefulWidget {
  const ShoppingScreen({
    super.key,
    required this.projectController,
  });

  final ProjectController projectController;

  @override
  State<ShoppingScreen> createState() => _ShoppingScreenState();
}

class _ShoppingScreenState extends State<ShoppingScreen> {
  bool _hidePurchased = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controller = widget.projectController;
    final allItems = controller.shoppingItems;
    final items = _hidePurchased
        ? allItems.where((s) => !s.isPurchased).toList()
        : allItems;
    final purchasedTotal = allItems
        .where((s) => s.isPurchased)
        .fold<double>(0, (sum, s) => sum + s.totalPrice);
    final remainingTotal = allItems
        .where((s) => !s.isPurchased)
        .fold<double>(0, (sum, s) => sum + s.totalPrice);
    final purchasedCount = allItems.where((s) => s.isPurchased).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: KpiTile(
                label: 'Purchased',
                value: controller.formatMoney(purchasedTotal),
                subtitle: '$purchasedCount/${allItems.length} items bought',
                icon: Icons.shopping_bag_outlined,
                accentColor: const Color(0xFF15803D),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: KpiTile(
                label: 'Remaining list',
                value: controller.formatMoney(remainingTotal),
                subtitle: '${allItems.length - purchasedCount} left to buy',
                icon: Icons.shopping_cart_outlined,
                accentColor: colors.tertiary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            FilterChip(
              label: const Text('Hide purchased'),
              selected: _hidePurchased,
              onSelected: (value) => setState(() => _hidePurchased = value),
            ),
            const Spacer(),
            Text(
              'Tap to check off',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final item in items) ...[
          _ShoppingCard(
            item: item,
            formatMoney: controller.formatMoney,
            onToggle: () => controller.toggleShoppingItem(item.id),
          ),
          const SizedBox(height: 10),
        ],
        if (items.isEmpty)
          SectionCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'All shopping items have been purchased!',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ShoppingCard extends StatelessWidget {
  const _ShoppingCard({
    required this.item,
    required this.formatMoney,
    required this.onToggle,
  });

  final ShoppingItem item;
  final String Function(double) formatMoney;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SectionCard(
      padding: const EdgeInsets.fromLTRB(8, 10, 16, 10),
      onTap: onToggle,
      child: Row(
        children: [
          Checkbox(
            value: item.isPurchased,
            onChanged: (_) => onToggle(),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    decoration:
                        item.isPurchased ? TextDecoration.lineThrough : null,
                    color: item.isPurchased
                        ? colors.onSurfaceVariant
                        : colors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.quantity} ${item.unit}  •  ${item.category}  •  ${item.roomName}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatMoney(item.totalPrice),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: item.isPurchased
                      ? colors.onSurfaceVariant
                      : colors.primary,
                ),
              ),
              Text(
                '${formatMoney(item.unitPrice)}/${item.unit}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
