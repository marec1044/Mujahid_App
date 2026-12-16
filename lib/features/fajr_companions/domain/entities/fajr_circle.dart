class FajrCircle {
  FajrCircle({
    required this.id,
    required this.name,
    this.description = '',
    required this.ownerUserId,
    required List<String> memberUserIds,
    required this.createdAt,
  }) : memberUserIds = List.unmodifiable(memberUserIds);

  final String id;
  final String name;
  final String description;
  final String ownerUserId;
  final List<String> memberUserIds;
  final DateTime createdAt;

  int get memberCount => memberUserIds.length;
}
