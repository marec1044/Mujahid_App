class FajrGroupMember {
  const FajrGroupMember({
    required this.uid,
    required this.displayName,
    required this.username,
    required this.role,
    required this.consentToAlerts,
    required this.consentToStatusSharing,
    required this.consentToRetries,
    required this.active,
  });

  final String uid;
  final String displayName;
  final String username;
  final String role;
  final bool consentToAlerts;
  final bool consentToStatusSharing;
  final bool consentToRetries;
  final bool active;
}
