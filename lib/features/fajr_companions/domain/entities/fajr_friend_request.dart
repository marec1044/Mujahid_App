class FajrFriendRequest {
  const FajrFriendRequest({
    required this.id,
    required this.fromUid,
    required this.toUid,
    required this.fromName,
    required this.fromUsername,
    required this.toName,
    required this.createdAt,
    required this.status,
  });

  final String id;
  final String fromUid;
  final String toUid;
  final String fromName;
  final String fromUsername;
  final String toName;
  final DateTime createdAt;
  final String status;
}
