class PropertyItem {
  final int id;
  final String name;
  final String? propertyType;

  PropertyItem({required this.id, required this.name, this.propertyType});

  bool get isIndustrial {
    final t = (propertyType ?? '').toLowerCase();
    if (t.contains('industrial') ||
        t.contains('commercial') ||
        t.contains('corporate')) {
      return true;
    }
    final n = name.toLowerCase();
    return n.contains('house') ||
        n.contains('industrial') ||
        n.contains('commercial') ||
        n.contains('corporate');
  }

  factory PropertyItem.fromJson(
    Map<String, dynamic> json,
    String idKey,
    String nameKey,
  ) {
    final rawType =
        (json['property_type'] ??
                json['society_type'] ??
                json['property_profile'])
            ?.toString()
            .trim();
    return PropertyItem(
      id: json[idKey] as int,
      name: json[nameKey].toString(),
      propertyType: (rawType != null && rawType.isNotEmpty) ? rawType : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PropertyItem &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => name;
}

class DeskGroup<T> {
  final String groupName;
  final List<T> items;

  const DeskGroup({required this.groupName, required this.items});
}

class PropertySortHelper {
  static final RegExp _chunkRegex = RegExp(r'(\d+|\D+)');
  static final RegExp _seatSuffixRegex = RegExp(
    r'^(.+?)(?:[-_\s]+(?:S|SEAT[-_\s]*))(\d+)$',
    caseSensitive: false,
  );

  /// Natural alphanumeric comparison so D-2-S1 < D-10-S1 and S2 < S10.
  static int compareNatural(String a, String b) {
    final chunksA = _chunkRegex.allMatches(a.trim()).map((m) => m.group(0)!).toList();
    final chunksB = _chunkRegex.allMatches(b.trim()).map((m) => m.group(0)!).toList();
    final minLen = chunksA.length < chunksB.length ? chunksA.length : chunksB.length;

    for (int i = 0; i < minLen; i++) {
      final ca = chunksA[i];
      final cb = chunksB[i];
      final na = int.tryParse(ca);
      final nb = int.tryParse(cb);
      if (na != null && nb != null) {
        final cmp = na.compareTo(nb);
        if (cmp != 0) return cmp;
      } else {
        final cmp = ca.toLowerCase().compareTo(cb.toLowerCase());
        if (cmp != 0) return cmp;
      }
    }
    return chunksA.length.compareTo(chunksB.length);
  }

  /// Extracts the desk group prefix from seat labels like `D-304-S1` -> `D-304`.
  static String deskGroupName(String raw) {
    final trimmed = raw.trim();
    final match = _seatSuffixRegex.firstMatch(trimmed);
    if (match != null) {
      return match.group(1)!.trim();
    }
    return trimmed;
  }

  /// Groups seats by desk prefix and sorts both groups and seats naturally.
  static List<DeskGroup<T>> groupAndSortByDesk<T>(List<T> items) {
    final Map<String, List<T>> grouped = {};
    for (final item in items) {
      final key = deskGroupName(item.toString());
      grouped.putIfAbsent(key, () => []).add(item);
    }

    final sortedKeys = grouped.keys.toList()..sort(compareNatural);
    return sortedKeys.map((key) {
      final list = grouped[key]!
        ..sort((a, b) => compareNatural(a.toString(), b.toString()));
      return DeskGroup<T>(groupName: key, items: list);
    }).toList();
  }
}
