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
