class AppUser {
  const AppUser({
    required this.uid,
    this.email,
    this.displayName,
    this.photoUrl,
    this.providerIds = const <String>[],
  });

  final String uid;
  final String? email;
  final String? displayName;
  final String? photoUrl;

  /// Firebase provider ids linked to this account, e.g. `google.com`.
  final List<String> providerIds;

  bool get isAnonymous => false;
}
