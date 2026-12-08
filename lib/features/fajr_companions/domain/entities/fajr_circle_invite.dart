class FajrCircleInvite {
  const FajrCircleInvite({
    required this.id,
    required this.circleId,
    required this.code,
    required this.createdByUserId,
    required this.expiresAt,
  });

  final String id;
  final String circleId;
  final String code;
  final String createdByUserId;
  final DateTime expiresAt;

  bool isExpiredAt(DateTime now) => !expiresAt.isAfter(now);
}
