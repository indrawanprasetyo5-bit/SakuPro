import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saku_pro/db/database_helper.dart';
import 'package:saku_pro/main.dart';
import 'package:saku_pro/models/transaction_item.dart';
import 'package:saku_pro/services/export_backup_service.dart';
import 'package:saku_pro/services/finance_controller.dart';
import 'package:saku_pro/services/price_tracker_service.dart';
import 'package:saku_pro/widgets/budget_dialog.dart';
import 'package:saku_pro/widgets/price_tracker_sheet.dart';

void main() {
  group('SakuProWann v1.8.0 signature features', () {
    test('Payday cycle and 7-day burn-rate depletion forecast calculate accurately', () async {
      final controller = FinanceController(
        customStore: InMemorySakuStore(),
        clock: () => DateTime(2026, 11, 27, 10),
      );
      await controller.initialize();
      await controller.setMonthlyBudget(3000000);
      await controller.setPaydayStartDay(25);

      final cycle = controller.activeBudgetCycle;
      expect(cycle.$1, DateTime(2026, 11, 25));
      expect(cycle.$2, DateTime(2026, 12, 24, 23, 59, 59));
      expect(controller.activeBudgetCycleLabel, '25 Nov - 24 Des');

      final bca = controller.wallets.firstWhere((w) => w.name == 'BCA');

      // Pre-cycle expense (Nov 20) must be excluded from the active Nov 25 - Dec 24 cycle.
      await controller.addTransaction(
        TransactionModel(
          kind: TransactionKind.expense,
          amount: 500000,
          category: 'Belanja',
          note: 'Belanja sebelum gajian',
          walletId: bca.id!,
          transactionDate: DateTime(2026, 11, 20, 14),
          createdAt: DateTime(2026, 11, 20, 14),
        ),
      );

      // In-cycle heavy burn: Rp 900.000 over 3 elapsed days (25..27 Nov) -> Rp 300.000/hari.
      await controller.addTransaction(
        TransactionModel(
          kind: TransactionKind.expense,
          amount: 900000,
          category: 'Belanja',
          note: 'Belanja awal gajian',
          walletId: bca.id!,
          transactionDate: DateTime(2026, 11, 26, 18),
          createdAt: DateTime(2026, 11, 26, 18),
        ),
      );

      final snap = controller.safeToSpend;
      expect(snap.monthlyExpense, 900000);
      expect(snap.remainingBudget, 2100000);
      expect(snap.remainingDays, 28);
      expect(snap.recentDailyBurn, 300000);
      expect(snap.projectedDepletionDate, isNotNull);
      expect(snap.daysShortOfCycle, greaterThan(0));
    });

    test('Work-hours conversion formats efforts, respects privacy toggle, and injects analytics insight', () async {
      final controller = FinanceController(
        customStore: InMemorySakuStore(),
        clock: () => DateTime(2026, 11, 27, 12),
      );
      await controller.initialize();
      await controller.setWorkHoursConfig(
        monthlyIncome: 6400000,
        hoursPerMonth: 160,
      );

      expect(controller.isWorkHoursEnabled, isTrue);
      expect(controller.hourlyWage, 40000);
      expect(controller.formatWorkEffort(20000), '30 menit kerja');
      expect(controller.formatWorkEffort(100000), '2,5 jam kerja');
      expect(controller.formatWorkEffort(400000), '1,3 hari kerja');

      await controller.toggleHideBalance();
      expect(controller.formatWorkEffort(100000), isNull);
      expect(
        controller.formatWorkEffort(100000, respectPrivacy: false),
        '2,5 jam kerja',
      );
      await controller.toggleHideBalance();

      final cash = controller.wallets.firstWhere((w) => w.name == 'Cash');
      await controller.addTransaction(
        TransactionModel(
          kind: TransactionKind.expense,
          amount: 100000,
          category: 'Makan & Minum',
          note: 'Makan malam',
          walletId: cash.id!,
          transactionDate: DateTime(2026, 11, 27, 19),
          createdAt: DateTime(2026, 11, 27, 19),
        ),
      );

      final report = controller.buildMonthlyReport(DateTime(2026, 11));
      expect(
        report.insights.any(
          (line) => line.contains('Total pengeluaran bulan ini setara dengan'),
        ),
        isTrue,
      );
    });

    test('Cooling-off wishlist tracks savings, Goal allocation, purchase flow, and JSON backup round-trip', () async {
      var now = DateTime(2026, 11, 27, 10);
      final controller = FinanceController(
        customStore: InMemorySakuStore(),
        clock: () => now,
      );
      await controller.initialize();
      await controller.setPaydayStartDay(25);
      await controller.setWorkHoursConfig(
        monthlyIncome: 6000000,
        hoursPerMonth: 160,
      );
      await controller.addGoal(name: 'Dana Darurat', targetAmount: 5000000);

      final bca = controller.wallets.firstWhere((w) => w.name == 'BCA');
      await controller.addTransaction(
        TransactionModel(
          kind: TransactionKind.income,
          amount: 5000000,
          category: 'Gaji',
          note: 'Gaji',
          walletId: bca.id!,
          transactionDate: now,
          createdAt: now,
        ),
      );

      await controller.addCoolingWish(
        title: 'Sepatu Lari',
        amount: 750000,
        category: 'Belanja',
        coolingHours: 72,
      );
      await controller.addCoolingWish(
        title: 'Earbuds Diskon',
        amount: 450000,
        category: 'Hiburan',
        reason: 'Takut FOMO',
        coolingHours: 24,
      );

      expect(controller.activeCoolingWishes.length, 2);
      expect(controller.unlockedCoolingWishes, isEmpty);

      // Advance clock 25 hours so the 24h wish unlocks while 72h remains waiting.
      now = now.add(const Duration(hours: 25));
      expect(controller.unlockedCoolingWishes.length, 1);
      expect(controller.unlockedCoolingWishes.first.title, 'Earbuds Diskon');

      final earbuds = controller.unlockedCoolingWishes.first;
      final goal = controller.goals.first;
      await controller.markWishResisted(
        earbuds.id,
        moveToGoalId: goal.id,
        sourceWalletId: bca.id,
      );

      expect(controller.totalImpulseSavedAmount, 450000);
      expect(controller.resistedWishCount, 1);
      expect(controller.goals.first.currentAmount, 450000);

      final sepatu = controller.activeCoolingWishes.single;
      await controller.markWishBought(sepatu.id, walletId: bca.id!);
      expect(controller.activeCoolingWishes, isEmpty);
      expect(
        controller.transactions.any(
          (t) => t.note == 'Sepatu Lari' && t.amount == 750000,
        ),
        isTrue,
      );

      // Backup & restore preserves payday cycle, work hours, and cooling wishlist history.
      final snap = await controller.createBackupSnapshot();
      final rawJson = ExportBackupService.encodeBackupJson(snap);

      final restored = FinanceController(
        customStore: InMemorySakuStore(),
        clock: () => now,
      );
      await restored.initialize();
      await restored.restoreFromBackupJson(rawJson);

      expect(restored.paydayStartDay, 25);
      expect(restored.workMonthlyIncome, 6000000);
      expect(restored.workHoursPerMonth, 160);
      expect(restored.totalImpulseSavedAmount, 450000);
      expect(restored.coolingWishes.length, 2);
    });

    test('PriceTrackerService extracts unit prices and identifies cheapest store across receipts', () {
      final txs = <TransactionModel>[
        TransactionModel(
          id: 1,
          kind: TransactionKind.expense,
          amount: 40000,
          category: 'Belanja',
          note: 'Alfamart',
          walletId: 1,
          transactionDate: DateTime(2026, 11, 10),
          createdAt: DateTime(2026, 11, 10),
          receiptDetail:
              'Toko: Alfamart\nRincian item (2):\n- Susu UHT 1L · Rp 19.500\n- Roti Tawar · Rp 16.000',
        ),
        TransactionModel(
          id: 2,
          kind: TransactionKind.expense,
          amount: 65000,
          category: 'Belanja',
          note: 'Indomaret',
          walletId: 1,
          transactionDate: DateTime(2026, 11, 25),
          createdAt: DateTime(2026, 11, 25),
          receiptDetail:
              'Toko: Indomaret\nRincian item (2):\n- 2x Susu UHT 1L · Rp 43.000\n- Kopi Botol · Rp 22.000',
        ),
      ];

      final tracked = PriceTrackerService.extractFromTransactions(txs);
      expect(tracked.length, 3);

      final susu = tracked.firstWhere((e) => e.normalizedKey == 'susu uht 1l');
      expect(susu.entries.length, 2);
      expect(susu.latestPrice, 21500);
      expect(susu.cheapestPrice, 19500);
      expect(susu.cheapestMerchant, 'Alfamart');
      expect(susu.priceDeltaPercent, closeTo(10.26, 0.2));
    });

    testWidgets('Tahan 72 Jam tab, PriceTrackerSheet, and BudgetDialog render cleanly at 360dp and 1.3x text scale', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final controller = FinanceController(
        customStore: InMemorySakuStore(),
        clock: () => DateTime(2026, 11, 27, 14),
      );
      await controller.initialize();
      await controller.setPaydayStartDay(25);
      await controller.setWorkHoursConfig(
        monthlyIncome: 6400000,
        hoursPerMonth: 160,
      );
      await controller.addCoolingWish(
        title: 'Monitor Kerja',
        amount: 1600000,
        category: 'Belanja',
        coolingHours: 72,
      );

      final cash = controller.wallets.firstWhere((w) => w.name == 'Cash');
      await controller.addTransaction(
        TransactionModel(
          kind: TransactionKind.expense,
          amount: 43000,
          category: 'Belanja',
          note: 'Indomaret',
          walletId: cash.id!,
          transactionDate: DateTime(2026, 11, 26),
          createdAt: DateTime(2026, 11, 26),
          receiptDetail: 'Rincian item (1):\n- 2x Susu UHT 1L · Rp 43.000',
        ),
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 780),
            textScaler: TextScaler.linear(1.3),
            disableAnimations: true,
          ),
          child: SakuProApp(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      // Open BudgetDialog via Hero Atur Limit and verify Payday Cycle section.
      await tester.tap(find.text('Atur Limit'));
      await tester.pumpAndSettle();
      expect(find.byType(BudgetDialog), findsOneWidget);
      expect(find.text('Siklus Tanggal Gajian'), findsOneWidget);
      await tester.tap(find.byTooltip('Tutup'));
      await tester.pumpAndSettle();

      // Navigate to Rencana -> Tahan 72 Jam tab.
      await tester.tap(find.text('Rencana'));
      await tester.pumpAndSettle();
      final coolingTabFinder = find.text('Tahan 72 Jam');
      await tester.ensureVisible(coolingTabFinder);
      await tester.pumpAndSettle();
      await tester.tap(coolingTabFinder);
      await tester.pumpAndSettle();
      expect(find.text('Monitor Kerja'), findsOneWidget);
      expect(find.text('Batal Beli'), findsOneWidget);

      // Navigate to Analitik -> open PriceTrackerSheet.
      await tester.tap(find.text('Analitik'));
      await tester.pumpAndSettle();
      final priceCard = find.text('Pelacak Harga Struk');
      await tester.scrollUntilVisible(
        priceCard,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(priceCard);
      await tester.pumpAndSettle();

      expect(find.byType(PriceTrackerSheet), findsOneWidget);
      expect(find.text('Susu UHT 1L'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
