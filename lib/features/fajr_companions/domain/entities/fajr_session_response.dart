enum FajrResponseStatus {
  notificationSent,
  delivered,
  reminderOpened,
  confirmedAwake,
  requestedReminder,
  notParticipating,
  noResponse,
  deliveryFailed,
}

class FajrSessionResponse {
  const FajrSessionResponse({
    required this.uid,
    required this.displayName,
    required this.status,
    required this.attemptCount,
    this.updatedAt,
  });

  final String uid;
  final String displayName;
  final FajrResponseStatus status;
  final int attemptCount;
  final DateTime? updatedAt;
}
