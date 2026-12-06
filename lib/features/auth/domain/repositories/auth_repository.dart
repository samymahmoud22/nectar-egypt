import '../entities/user_entity.dart';

abstract class AuthRepository {
  UserEntity? get currentUser;
  Stream<UserEntity?> get authStateChanges;

  Future<UserEntity> signInWithEmail({
    required String email,
    required String password,
  });

  Future<UserEntity> signUpWithEmail({
    required String name,
    required String email,
    required String phone,
    required String password,
  });

  Future<void> sendPasswordResetEmail(String email);

  Future<void> verifyPhoneNumber({
    required String phoneNumber,
    int? forceResendingToken,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(UserEntity user) onAutoVerified,
    required void Function(String message) onFailed,
  });

  Future<UserEntity> verifyPhoneOtp({
    required String verificationId,
    required String smsCode,
  });

  Future<void> updateUserLocation({
    required String zone,
    required String area,
  });

  Future<void> updateProfile({required String name, required String phone});

  Future<void> saveFcmToken();

  Future<void> signOut();
}
