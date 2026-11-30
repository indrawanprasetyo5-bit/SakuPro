enum CoolingWishStatus {
  waiting('waiting', 'Menunggu'),
  bought('bought', 'Jadi Beli'),
  resisted('resisted', 'Berhasil Ditahan');

  const CoolingWishStatus(this.code, this.label);

  final String code;
  final String label;

  static CoolingWishStatus fromCode(String? raw) {
    for (final s in CoolingWishStatus.values) {
      if (s.code == raw) {
        return s;
      }
    }
    return CoolingWishStatus.waiting;
  }
}

class CoolingWishItem {
  const CoolingWishItem({
    required this.id,
    required this.title,
    required this.amount,
    required this.category,
    this.reason = '',
    required this.createdAt,
    required this.unlockAt,
    this.status = CoolingWishStatus.waiting,
    this.resolvedAt,
  });

  final String id;
  final String title;
  final int amount;
  final String category;
  final String reason;
  final DateTime createdAt;
  final DateTime unlockAt;
  final CoolingWishStatus status;
  final DateTime? resolvedAt;

  bool get isActive => status == CoolingWishStatus.waiting;

  bool isUnlockedAt(DateTime now) => isActive && !now.isBefore(unlockAt);

  Duration remainingAt(DateTime now) =>
      unlockAt.isAfter(now) ? unlockAt.difference(now) : Duration.zero;

  double progressAt(DateTime now) {
    final totalMs = unlockAt.difference(createdAt).inMilliseconds;
    if (totalMs <= 0) {
      return 1.0;
    }
    final elapsedMs = now.difference(createdAt).inMilliseconds;
    return (elapsedMs / totalMs).clamp(0.0, 1.0);
  }

  CoolingWishItem copyWith({
    String? id,
    String? title,
    int? amount,
    String? category,
    String? reason,
    DateTime? createdAt,
    DateTime? unlockAt,
    CoolingWishStatus? status,
    DateTime? resolvedAt,
    bool clearResolvedAt = false,
  }) {
    return CoolingWishItem(
      id: id ?? this.id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      reason: reason ?? this.reason,
      createdAt: createdAt ?? this.createdAt,
      unlockAt: unlockAt ?? this.unlockAt,
      status: status ?? this.status,
      resolvedAt: clearResolvedAt ? null : (resolvedAt ?? this.resolvedAt),
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'title': title,
      'amount': amount,
      'category': category,
      'reason': reason,
      'created_at': createdAt.toIso8601String(),
      'unlock_at': unlockAt.toIso8601String(),
      'status': status.code,
      'resolved_at': resolvedAt?.toIso8601String(),
    };
  }

  factory CoolingWishItem.fromJson(Map<String, Object?> map) {
    final created =
        DateTime.tryParse((map['created_at'] as String?) ?? '') ??
        DateTime.now();
    final unlock =
        DateTime.tryParse((map['unlock_at'] as String?) ?? '') ??
        created.add(const Duration(hours: 72));
    final resolvedRaw = map['resolved_at'] as String?;

    return CoolingWishItem(
      id: (map['id'] as String?) ?? '${created.millisecondsSinceEpoch}',
      title: (map['title'] as String?) ?? '',
      amount: (map['amount'] as num?)?.toInt() ?? 0,
      category: (map['category'] as String?) ?? 'Belanja',
      reason: (map['reason'] as String?) ?? '',
      createdAt: created,
      unlockAt: unlock,
      status: CoolingWishStatus.fromCode(map['status'] as String?),
      resolvedAt: resolvedRaw != null ? DateTime.tryParse(resolvedRaw) : null,
    );
  }
}

class ItemPricePoint {
  const ItemPricePoint({
    required this.unitPrice,
    required this.totalPrice,
    required this.quantity,
    required this.merchant,
    required this.date,
    this.transactionId,
  });

  final int unitPrice;
  final int totalPrice;
  final int quantity;
  final String merchant;
  final DateTime date;
  final int? transactionId;
}

class TrackedItemPriceHistory {
  const TrackedItemPriceHistory({
    required this.normalizedKey,
    required this.displayName,
    required this.entries,
  });

  final String normalizedKey;
  final String displayName;
  final List<ItemPricePoint> entries;

  int get latestPrice => entries.isNotEmpty ? entries.first.unitPrice : 0;

  int get cheapestPrice {
    if (entries.isEmpty) {
      return 0;
    }
    var minPrice = entries.first.unitPrice;
    for (final e in entries) {
      if (e.unitPrice < minPrice) {
        minPrice = e.unitPrice;
      }
    }
    return minPrice;
  }

  String get cheapestMerchant {
    if (entries.isEmpty) {
      return '';
    }
    var best = entries.first;
    for (final e in entries) {
      if (e.unitPrice < best.unitPrice) {
        best = e;
      }
    }
    return best.merchant;
  }

  int get highestPrice {
    if (entries.isEmpty) {
      return 0;
    }
    var maxPrice = entries.first.unitPrice;
    for (final e in entries) {
      if (e.unitPrice > maxPrice) {
        maxPrice = e.unitPrice;
      }
    }
    return maxPrice;
  }

  double? get priceDeltaPercent {
    if (entries.length < 2) {
      return null;
    }
    final oldest = entries.last.unitPrice;
    if (oldest <= 0) {
      return null;
    }
    return ((latestPrice - oldest) / oldest) * 100.0;
  }
}
