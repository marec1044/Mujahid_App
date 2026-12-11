class FajrUserProfile {
  const FajrUserProfile({
    required this.uid,
    required this.username,
    required this.displayName,
    this.photoUrl,
  });

  final String uid;
  final String username;
  final String displayName;
  final String? photoUrl;
}
