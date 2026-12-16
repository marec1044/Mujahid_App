import 'package:firebase_auth/firebase_auth.dart';
import 'package:mujahid/features/auth/domain/entities/app_user.dart';

class UserModel extends AppUser {
  const UserModel({
    required super.uid,
    super.email,
    super.displayName,
    super.photoUrl,
    super.providerIds,
  });

  factory UserModel.fromFirebaseUser(User user) {
    return UserModel(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      photoUrl: user.photoURL,
      providerIds: [
        for (final provider in user.providerData) provider.providerId,
      ],
    );
  }
}
