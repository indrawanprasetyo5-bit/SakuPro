import '../models/signature_models.dart';
import '../models/transaction_item.dart';

class PriceTrackerService {
  PriceTrackerService._();

  static final RegExp _leadingQtyRegex = RegExp(r'^(\d{1,2})\s*[xX]\s+');

  static List<TrackedItemPriceHistory> extractFromTransactions(
    List<TransactionModel> transactions,
  ) {
    final grouped = <String, List<ItemPricePoint>>{};
    final displayNames = <String, String>{};

    for (final tx in transactions) {
      if (tx.kind != TransactionKind.expense || !tx.hasReceiptDetail) {
        continue;
      }
      final merchant = tx.note.trim().isNotEmpty ? tx.note.trim() : tx.category;
      final lines = tx.receiptDetail.split('\n');

      for (final rawLine in lines) {
        final trimmed = rawLine.trim();
        if (!trimmed.startsWith('- ')) {
          continue;
        }
        final body = trimmed.substring(2).trim();
        final sepIdx = body.lastIndexOf(' · ');
        if (sepIdx <= 0) {
          continue;
        }

        var itemLabel = body.substring(0, sepIdx).trim();
        final priceText = body.substring(sepIdx + 3).trim();
        final digits = priceText.replaceAll(RegExp(r'[^0-9]'), '');
        final totalPrice = int.tryParse(digits) ?? 0;
        if (totalPrice <= 0) {
          continue;
        }

        var qty = 1;
        final qtyMatch = _leadingQtyRegex.firstMatch(itemLabel);
        if (qtyMatch != null) {
          qty = (int.tryParse(qtyMatch.group(1)!) ?? 1).clamp(1, 99);
          itemLabel = itemLabel.substring(qtyMatch.end).trim();
        }

        final key = _normalizeItemKey(itemLabel);
        if (key.length < 2) {
          continue;
        }

        final unitPrice = qty > 1 ? (totalPrice / qty).round() : totalPrice;
        if (unitPrice <= 0) {
          continue;
        }

        displayNames[key] ??= itemLabel;
        grouped.putIfAbsent(key, () => <ItemPricePoint>[]).add(
          ItemPricePoint(
            unitPrice: unitPrice,
            totalPrice: totalPrice,
            quantity: qty,
            merchant: merchant,
            date: tx.transactionDate,
            transactionId: tx.id,
          ),
        );
      }
    }

    final result = <TrackedItemPriceHistory>[];
    for (final entry in grouped.entries) {
      final sortedEntries = List<ItemPricePoint>.from(entry.value)
        ..sort((a, b) => b.date.compareTo(a.date));
      result.add(
        TrackedItemPriceHistory(
          normalizedKey: entry.key,
          displayName: displayNames[entry.key] ?? entry.key,
          entries: sortedEntries,
        ),
      );
    }

    result.sort((a, b) {
      final aComparable = a.entries.length >= 2 ? 1 : 0;
      final bComparable = b.entries.length >= 2 ? 1 : 0;
      if (aComparable != bComparable) {
        return bComparable.compareTo(aComparable);
      }
      final countCmp = b.entries.length.compareTo(a.entries.length);
      if (countCmp != 0) {
        return countCmp;
      }
      return b.entries.first.date.compareTo(a.entries.first.date);
    });

    return result;
  }

  static String _normalizeItemKey(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
