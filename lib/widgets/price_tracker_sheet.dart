import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/signature_models.dart';
import '../services/finance_controller.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/currency_format.dart';

class PriceTrackerSheet extends StatefulWidget {
  const PriceTrackerSheet({super.key, required this.controller});

  final FinanceController controller;

  static Future<void> show(
    BuildContext context, {
    required FinanceController controller,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: SakuMotion.sheetStyle,
      builder: (ctx) => PriceTrackerSheet(controller: controller),
    );
  }

  @override
  State<PriceTrackerSheet> createState() => _PriceTrackerSheetState();
}

class _PriceTrackerSheetState extends State<PriceTrackerSheet> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saku = context.saku;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final allItems = widget.controller.trackedReceiptPrices;
        final comparableCount =
            allItems.where((e) => e.entries.length >= 2).length;
        final q = _searchController.text.trim().toLowerCase();
        final filtered = q.isEmpty
            ? allItems
            : allItems.where((item) {
                return item.displayName.toLowerCase().contains(q) ||
                    item.entries.any(
                      (e) => e.merchant.toLowerCase().contains(q),
                    );
              }).toList();

        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.86,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (ctx, scrollController) {
            return Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: saku.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Pelacak Harga Struk',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                Text(
                                  '${allItems.length} barang terlacak · $comparableCount punya perbandingan harga',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: saku.textMuted,
                                    fontFeatures: AppTheme.tabularNums,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Tutup',
                            onPressed: () => Navigator.of(context).pop(),
                            icon: Icon(
                              Icons.close_rounded,
                              color: saku.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      if (allItems.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 10),
                        TextField(
                          controller: _searchController,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: 'Cari nama barang atau toko...',
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              color: saku.textMuted,
                            ),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Hapus pencarian',
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() {});
                                    },
                                    icon: const Icon(Icons.clear_rounded),
                                  )
                                : null,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Divider(height: 1, color: saku.border),
                Expanded(
                  child: allItems.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: saku.brandSoft,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(
                                    Icons.local_offer_outlined,
                                    color: saku.brandInteractive,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Belum Ada Barang Struk Terlacak',
                                  textAlign: TextAlign.center,
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Scan struk belanja dari Indomaret, Alfamart, atau warung agar riwayat harga satuan dan toko termurahnya otomatis muncul di sini.',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                        )
                      : filtered.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'Tidak ada barang yang cocok dengan pencarian.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) => _TrackedItemCard(
                            item: filtered[index],
                            hideBalance: widget.controller.hideBalance,
                          ),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _TrackedItemCard extends StatelessWidget {
  const _TrackedItemCard({
    required this.item,
    required this.hideBalance,
  });

  final TrackedItemPriceHistory item;
  final bool hideBalance;

  @override
  Widget build(BuildContext context) {
    final saku = context.saku;
    final delta = item.priceDeltaPercent;
    final String deltaLabel;
    final Color deltaColor;
    final Color deltaBg;

    if (delta == null) {
      deltaLabel = '${item.entries.length}x beli';
      deltaColor = saku.textSecondary;
      deltaBg = saku.surfaceElevated;
    } else if (delta > 0.5) {
      deltaLabel = '+${delta.round()}%';
      deltaColor = saku.expense;
      deltaBg = saku.expenseSoft;
    } else if (delta < -0.5) {
      deltaLabel = '${delta.round()}%';
      deltaColor = saku.income;
      deltaBg = saku.incomeSoft;
    } else {
      deltaLabel = 'Stabil';
      deltaColor = saku.income;
      deltaBg = saku.incomeSoft;
    }

    return Material(
      color: saku.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: saku.border),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          title: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  item.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: deltaBg,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  deltaLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: deltaColor,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    item.entries.length >= 2
                        ? 'Termurah: ${IdrFormat.currency(item.cheapestPrice, hidden: hideBalance)} (${item.cheapestMerchant})'
                        : '${item.entries.first.merchant} · ${DateFormat('dd MMM').format(item.entries.first.date)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: saku.textMuted,
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  IdrFormat.currency(item.latestPrice, hidden: hideBalance),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: saku.textPrimary,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
              ],
            ),
          ),
          children: <Widget>[
            Divider(height: 1, color: saku.border),
            const SizedBox(height: 8),
            for (var i = 0; i < item.entries.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Text(
                    DateFormat('dd MMM yyyy').format(item.entries[i].date),
                    style: TextStyle(
                      fontSize: 12,
                      color: saku.textMuted,
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.entries[i].quantity > 1
                          ? '${item.entries[i].merchant} (${item.entries[i].quantity}x)'
                          : item.entries[i].merchant,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: saku.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    IdrFormat.currency(
                      item.entries[i].unitPrice,
                      hidden: hideBalance,
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: item.entries[i].unitPrice == item.cheapestPrice &&
                              item.entries.length >= 2
                          ? saku.income
                          : saku.textPrimary,
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
