import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/category_meta.dart';
import '../models/roadmap_models.dart';
import '../models/signature_models.dart';
import '../models/transaction_item.dart';
import '../services/finance_controller.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/currency_format.dart';
import 'luxury_widgets.dart';
import 'wallet_brand_avatar.dart';

class PlanCoolingTab extends StatelessWidget {
  const PlanCoolingTab({super.key, required this.controller});

  final FinanceController controller;

  static Future<void> showModal(
    BuildContext context, {
    required FinanceController controller,
  }) {
    return showSakuBottomSheet<void>(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final saku = context.saku;
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.88,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const SizedBox(height: 12),
                const SakuSheetHandle(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Wishlist Tahan 72 Jam',
                          style: Theme.of(context).textTheme.titleLarge,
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
                ),
                Divider(height: 1, color: saku.border),
                Flexible(
                  child: PlanCoolingTab(
                    controller: controller,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = controller.activeCoolingWishes;
    final resisted = controller.resistedCoolingWishes;
    final hidden = controller.hideBalance;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 108),
      shrinkWrap: true,
      children: <Widget>[
        _CoolingSummaryCard(
          savedAmount: controller.totalImpulseSavedAmount,
          resistedCount: controller.resistedWishCount,
          activeCount: active.length,
          hideBalance: hidden,
          onAdd: () => _AddCoolingWishSheet.show(
            context,
            controller: controller,
          ),
        ),
        const SizedBox(height: 20),
        if (active.isEmpty && resisted.isEmpty)
          _EmptyCoolingCard(
            onAdd: () => _AddCoolingWishSheet.show(
              context,
              controller: controller,
            ),
          )
        else ...<Widget>[
          if (active.isNotEmpty) ...<Widget>[
            Text(
              'Sedang Ditahan (${active.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            for (final wish in active) ...<Widget>[
              _ActiveCoolingCard(
                wish: wish,
                controller: controller,
                onResist: () => _handleResistWish(context, controller, wish),
                onBuy: () => _handleBuyWish(context, controller, wish),
                onDelete: () => controller.deleteCoolingWish(wish.id),
              ),
              const SizedBox(height: 12),
            ],
          ],
          if (resisted.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Berhasil Ditahan (${resisted.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            for (final wish in resisted.take(8)) ...<Widget>[
              _ResistedWishRow(
                wish: wish,
                hideBalance: hidden,
                onDelete: () => controller.deleteCoolingWish(wish.id),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ],
      ],
    );
  }

  static Future<void> _handleResistWish(
    BuildContext context,
    FinanceController controller,
    CoolingWishItem wish,
  ) async {
    final goals = controller.goals.where((g) => !g.isCompleted).toList();
    if (goals.isEmpty || controller.wallets.isEmpty) {
      await controller.markWishResisted(wish.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Mantap! ${IdrFormat.currency(wish.amount)} terselamatkan dari belanja impulsif.',
            ),
          ),
        );
      }
      return;
    }

    final choice = await showSakuBottomSheet<(int?, int?)>(
      context: context,
      builder: (ctx) => _ResistGoalTransferSheet(
        wish: wish,
        goals: goals,
        controller: controller,
      ),
    );
    if (choice == null || !context.mounted) {
      return;
    }
    await controller.markWishResisted(
      wish.id,
      moveToGoalId: choice.$1,
      sourceWalletId: choice.$2,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            choice.$1 != null
                ? 'Hebat! ${IdrFormat.currency(wish.amount)} batal beli & langsung dialokasikan ke Goal.'
                : 'Mantap! ${IdrFormat.currency(wish.amount)} terselamatkan dari belanja impulsif.',
          ),
        ),
      );
    }
  }

  static Future<void> _handleBuyWish(
    BuildContext context,
    FinanceController controller,
    CoolingWishItem wish,
  ) async {
    if (controller.wallets.isEmpty) {
      return;
    }
    final selectedWalletId = await showSakuBottomSheet<int>(
      context: context,
      builder: (ctx) => _PickWalletForWishSheet(
        wish: wish,
        controller: controller,
      ),
    );
    if (selectedWalletId == null || !context.mounted) {
      return;
    }
    await controller.markWishBought(wish.id, walletId: selectedWalletId);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '"${wish.title}" dicatat ke pengeluaran (${IdrFormat.currency(wish.amount)}).',
          ),
        ),
      );
    }
  }
}

class _CoolingSummaryCard extends StatelessWidget {
  const _CoolingSummaryCard({
    required this.savedAmount,
    required this.resistedCount,
    required this.activeCount,
    required this.hideBalance,
    required this.onAdd,
  });

  final int savedAmount;
  final int resistedCount;
  final int activeCount;
  final bool hideBalance;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final saku = context.saku;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: saku.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: saku.borderStrong),
      ),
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
                      'Uang Terselamatkan dari Impulsif',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: saku.textMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        IdrFormat.currency(savedAmount, hidden: hideBalance),
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          color: saku.income,
                          fontFeatures: AppTheme.tabularNums,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                ),
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tahan'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '$resistedCount keinginan berhasil dibatalkan · $activeCount sedang menunggu masa tunggu',
            style: TextStyle(
              fontSize: 12.5,
              color: saku.textSecondary,
              fontFeatures: AppTheme.tabularNums,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActiveCoolingCard extends StatelessWidget {
  const _ActiveCoolingCard({
    required this.wish,
    required this.controller,
    required this.onResist,
    required this.onBuy,
    required this.onDelete,
  });

  final CoolingWishItem wish;
  final FinanceController controller;
  final VoidCallback onResist;
  final VoidCallback onBuy;
  final VoidCallback onDelete;

  String _countdownLabel(DateTime now) {
    if (wish.isUnlockedAt(now)) {
      return 'Siap Diputuskan';
    }
    final rem = wish.remainingAt(now);
    final days = rem.inDays;
    final hours = rem.inHours.remainder(24);
    final mins = rem.inMinutes.remainder(60);
    if (days > 0) {
      return 'Sisa $days hari $hours jam';
    }
    if (hours > 0) {
      return 'Sisa $hours jam $mins mnt';
    }
    return 'Sisa ${mins.clamp(1, 59)} menit';
  }

  @override
  Widget build(BuildContext context) {
    final saku = context.saku;
    final now = controller.now;
    final unlocked = wish.isUnlockedAt(now);
    final progress = wish.progressAt(now);
    final meta = CategoryCatalog.resolve(
      TransactionKind.expense,
      wish.category,
    );
    final effort = controller.formatWorkEffort(wish.amount);
    final badgeColor = unlocked ? saku.income : saku.warning;
    final badgeSoft = unlocked ? saku.incomeSoft : saku.warningSoft;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: saku.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: unlocked ? saku.income.withValues(alpha: 0.45) : saku.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: meta.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(meta.icon, size: 19, color: meta.color),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      wish.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${wish.category} · ${IdrFormat.currency(wish.amount, hidden: controller.hideBalance)}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: saku.textPrimary,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                    if (effort != null) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        'Setara $effort',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: saku.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Opsi wishlist',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 18,
                  color: saku.textMuted,
                ),
                onSelected: (val) {
                  if (val == 'delete') {
                    onDelete();
                  }
                },
                itemBuilder: (ctx) => const <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.delete_outline_rounded, size: 18),
                        SizedBox(width: 8),
                        Text('Hapus'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (wish.reason.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Alasan: ${wish.reason}',
              style: TextStyle(
                fontSize: 12.5,
                color: saku.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeSoft,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      unlocked
                          ? Icons.check_circle_outline_rounded
                          : Icons.hourglass_bottom_rounded,
                      size: 13,
                      color: badgeColor,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        _countdownLabel(now),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: badgeColor,
                          fontFeatures: AppTheme.tabularNums,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'Buka ${DateFormat('dd MMM HH:mm').format(wish.unlockAt)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: saku.textMuted,
                  fontFeatures: AppTheme.tabularNums,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SmoothProgressBar(
            value: progress,
            color: badgeColor,
            height: 6,
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: FilledButton.tonalIcon(
                  style: ButtonStyle(
                    backgroundColor: WidgetStatePropertyAll<Color>(
                      saku.incomeSoft,
                    ),
                    foregroundColor: WidgetStatePropertyAll<Color>(
                      saku.income,
                    ),
                    minimumSize: const WidgetStatePropertyAll<Size>(
                      Size(0, 42),
                    ),
                  ),
                  onPressed: onResist,
                  icon: const Icon(Icons.savings_outlined, size: 17),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Batal Beli'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                  ),
                  onPressed: onBuy,
                  icon: const Icon(Icons.shopping_bag_outlined, size: 17),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Jadi Beli'),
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

class _ResistedWishRow extends StatelessWidget {
  const _ResistedWishRow({
    required this.wish,
    required this.hideBalance,
    required this.onDelete,
  });

  final CoolingWishItem wish;
  final bool hideBalance;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final saku = context.saku;
    final date = wish.resolvedAt ?? wish.createdAt;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: saku.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: saku.border),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: saku.incomeSoft,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              Icons.check_rounded,
              size: 18,
              color: saku.income,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  wish.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  '${wish.category} · ${DateFormat('dd MMM yyyy').format(date)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: saku.textMuted,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '+${IdrFormat.currency(wish.amount, hidden: hideBalance)}',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: saku.income,
              fontFeatures: AppTheme.tabularNums,
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Hapus catatan wishlist',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
            onPressed: onDelete,
            icon: Icon(
              Icons.close_rounded,
              size: 17,
              color: saku.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCoolingCard extends StatelessWidget {
  const _EmptyCoolingCard({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final saku = context.saku;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: saku.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: saku.border),
      ),
      child: Column(
        children: <Widget>[
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: saku.warningSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.hourglass_bottom_rounded,
              color: saku.warning,
              size: 26,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Tahan Keinginan Sebelum Checkout',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Lagi kepengin beli barang non-mendesak? Tahan dulu 72 jam. Kalau setelah 3 hari ternyata tidak butuh, nominalnya masuk ke catatan uang terselamatkan.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Tahan Keinginan Pertama'),
          ),
        ],
      ),
    );
  }
}

class _AddCoolingWishSheet extends StatefulWidget {
  const _AddCoolingWishSheet({required this.controller});

  final FinanceController controller;

  static Future<void> show(
    BuildContext context, {
    required FinanceController controller,
  }) {
    return showSakuBottomSheet<void>(
      context: context,
      builder: (ctx) => _AddCoolingWishSheet(controller: controller),
    );
  }

  @override
  State<_AddCoolingWishSheet> createState() => _AddCoolingWishSheetState();
}

class _AddCoolingWishSheetState extends State<_AddCoolingWishSheet> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _reasonController = TextEditingController();
  String _selectedCategory = 'Belanja';
  int _selectedHours = 72;
  String? _error;

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  int _parsedAmount() {
    final digits = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digits) ?? 0;
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    final amount = _parsedAmount();
    if (title.length < 2) {
      setState(() => _error = 'Tulis nama barang atau keinginanmu.');
      return;
    }
    if (amount <= 0) {
      setState(() => _error = 'Masukkan perkiraan harga lebih dari Rp 0.');
      return;
    }
    HapticFeedback.lightImpact();
    await widget.controller.addCoolingWish(
      title: title,
      amount: amount,
      category: _selectedCategory,
      reason: _reasonController.text.trim(),
      coolingHours: _selectedHours,
    );
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final saku = context.saku;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final amount = _parsedAmount();
    final safe = widget.controller.safeToSpend;
    final effort = widget.controller.formatWorkEffort(
      amount,
      respectPrivacy: false,
    );

    final dailyDrop = amount > 0 && safe.remainingDays > 0
        ? (amount / safe.remainingDays).ceil()
        : 0;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SakuSheetHandle(),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Tahan Keinginan',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Beri jeda sebelum uang benar-benar keluar.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: saku.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _titleController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Barang / Keinginan',
                hintText: 'Mis. Sepatu lari, keyboard mekanik...',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              onChanged: (_) => setState(() => _error = null),
              decoration: const InputDecoration(
                prefixText: 'Rp ',
                labelText: 'Perkiraan Harga',
              ),
            ),
            if (amount > 0) ...<Widget>[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: saku.surfaceElevated,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: saku.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Dampak ke Aman Dipakai Hari Ini: -${IdrFormat.currency(dailyDrop)} / hari',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: saku.warning,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                    if (effort != null) ...<Widget>[
                      const SizedBox(height: 3),
                      Text(
                        'Setara $effort kamu',
                        style: TextStyle(
                          fontSize: 12,
                          color: saku.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Text('Durasi Tunggu', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: const <(int, String)>[
                (24, '24 Jam'),
                (72, '72 Jam (3 Hari)'),
                (168, '7 Hari'),
              ].map((opt) {
                return ChoiceChip(
                  label: Text(opt.$2),
                  selected: _selectedHours == opt.$1,
                  onSelected: (_) => setState(() => _selectedHours = opt.$1),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Text('Kategori', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: CategoryCatalog.forKind(TransactionKind.expense)
                  .take(6)
                  .map((cat) {
                return ChoiceChip(
                  label: Text(cat.name),
                  selected: _selectedCategory == cat.name,
                  onSelected: (_) =>
                      setState(() => _selectedCategory = cat.name),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _reasonController,
              decoration: const InputDecoration(
                labelText: 'Alasan tahan (opsional)',
                hintText: 'Mis. Cek masih pengen atau cuma FOMO promo...',
              ),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: saku.expense,
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.hourglass_bottom_rounded, size: 18),
              label: const Text('Mulai Masa Tunggu'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResistGoalTransferSheet extends StatefulWidget {
  const _ResistGoalTransferSheet({
    required this.wish,
    required this.goals,
    required this.controller,
  });

  final CoolingWishItem wish;
  final List<GoalModel> goals;
  final FinanceController controller;

  @override
  State<_ResistGoalTransferSheet> createState() =>
      _ResistGoalTransferSheetState();
}

class _ResistGoalTransferSheetState extends State<_ResistGoalTransferSheet> {
  int? _selectedGoalId;
  int? _selectedWalletId;

  @override
  void initState() {
    super.initState();
    _selectedGoalId = widget.goals.first.id;
    _selectedWalletId = widget.controller.wallets.first.id;
  }

  @override
  Widget build(BuildContext context) {
    final saku = context.saku;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SakuSheetHandle(),
            const SizedBox(height: 16),
            Text(
              'Batal Beli "${widget.wish.title}"!',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            Text(
              'Selamat, ${IdrFormat.currency(widget.wish.amount)} tidak jadi keluar. Mau langsung pindahkan nominal ini ke Goal tabungan?',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            Text('Pilih Goal Tujuan', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.goals.map((g) {
                return ChoiceChip(
                  label: Text(g.name),
                  selected: _selectedGoalId == g.id,
                  onSelected: (_) => setState(() => _selectedGoalId = g.id),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Text('Ambil Saldo dari Dompet', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.controller.wallets.map((w) {
                return ChoiceChip(
                  avatar: WalletBrandAvatar.fromWallet(
                    w,
                    size: 18,
                    borderRadius: 5,
                  ),
                  label: Text(w.name),
                  selected: _selectedWalletId == w.id,
                  onSelected: (_) => setState(() => _selectedWalletId = w.id),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        Navigator.of(context).pop<(int?, int?)>((null, null)),
                    child: const Text('Catat Hemat Saja'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: saku.income,
                      foregroundColor: Colors.white,
                    ),
                    onPressed:
                        _selectedGoalId != null && _selectedWalletId != null
                        ? () => Navigator.of(context).pop<(int?, int?)>((
                            _selectedGoalId,
                            _selectedWalletId,
                          ))
                        : null,
                    child: const Text('Pindah ke Goal'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PickWalletForWishSheet extends StatefulWidget {
  const _PickWalletForWishSheet({
    required this.wish,
    required this.controller,
  });

  final CoolingWishItem wish;
  final FinanceController controller;

  @override
  State<_PickWalletForWishSheet> createState() =>
      _PickWalletForWishSheetState();
}

class _PickWalletForWishSheetState extends State<_PickWalletForWishSheet> {
  int? _walletId;

  @override
  void initState() {
    super.initState();
    _walletId = widget.controller.wallets.first.id;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SakuSheetHandle(),
          const SizedBox(height: 16),
          Text(
            'Catat Pembelian "${widget.wish.title}"',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            'Pilih dompet sumber untuk mencatat pengeluaran ${IdrFormat.currency(widget.wish.amount)}.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.controller.wallets.map((w) {
              return ChoiceChip(
                avatar: WalletBrandAvatar.fromWallet(
                  w,
                  size: 18,
                  borderRadius: 5,
                ),
                label: Text(w.name),
                selected: _walletId == w.id,
                onSelected: (_) => setState(() => _walletId = w.id),
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _walletId != null
                      ? () => Navigator.of(context).pop(_walletId)
                      : null,
                  child: const Text('Catat Pengeluaran'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
