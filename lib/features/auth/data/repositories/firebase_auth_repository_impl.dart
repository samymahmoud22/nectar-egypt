import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/firebase/firebase_bootstrap.dart';
import '../../../../core/notifications/push_notification_service.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../models/user_model.dart';

class FirebaseAuthRepositoryImpl implements AuthRepository {
  FirebaseAuth? get _auth =>
      FirebaseBootstrap.isReady ? FirebaseAuth.instance : null;
  FirebaseFirestore? get _firestore =>
      FirebaseBootstrap.isReady ? FirebaseFirestore.instance : null;

  @override
  UserEntity? get currentUser {
    final user = _auth?.currentUser;
    if (user == null) return null;
    return UserEntity(
      uid: user.uid,
      name: user.displayName ?? 'Customer',
      email: user.email ?? '',
      phone: user.phoneNumber ?? '',
    );
  }

  @override
  Stream<UserEntity?> get authStateChanges {
    final auth = _auth;
    if (auth == null) {
      return Stream.value(null);
    }
    return auth.idTokenChanges().asyncMap((firebaseUser) async {
      if (firebaseUser == null) return null;
      return _loadOrCreateProfile(firebaseUser);
    });
  }

  Future<bool> _checkAdminClaim(User firebaseUser) async {
    try {
      final tokenResult = await firebaseUser.getIdTokenResult();
      return tokenResult.claims?['admin'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<UserEntity> _loadOrCreateProfile(
    User firebaseUser, {
    String? fallbackName,
    String? fallbackPhone,
  }) async {
    final isAdmin = await _checkAdminClaim(firebaseUser);
    unawaited(PushNotificationService.syncAdminTopic(isAdmin));

    final firestore = _firestore;
    if (firestore == null) {
      return UserEntity(
        uid: firebaseUser.uid,
        name: fallbackName ?? firebaseUser.displayName ?? 'Customer',
        email: firebaseUser.email ?? '',
        phone: fallbackPhone ?? firebaseUser.phoneNumber ?? '',
        isAdmin: isAdmin,
      );
    }

    final docRef = firestore.collection('users').doc(firebaseUser.uid);
    final snapshot = await docRef.get();
    if (snapshot.exists && snapshot.data() != null) {
      return UserModel.fromMap(
        snapshot.data()!,
        firebaseUser.uid,
        isAdmin: isAdmin,
      );
    }

    final profile = UserModel(
      uid: firebaseUser.uid,
      name: (fallbackName?.trim().isNotEmpty ?? false)
          ? fallbackName!.trim()
          : (firebaseUser.displayName ?? 'Nectar Customer'),
      email: firebaseUser.email ?? '',
      phone: (fallbackPhone?.trim().isNotEmpty ?? false)
          ? fallbackPhone!.trim()
          : (firebaseUser.phoneNumber ?? ''),
      isAdmin: isAdmin,
    );

    await docRef.set({
      ...profile.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    return profile;
  }

  void _ensureConfigured() {
    if (!FirebaseBootstrap.isReady) {
      throw Exception(
        'Firebase is not connected yet. Run `flutterfire configure` first.',
      );
    }
  }

  @override
  Future<UserEntity> signInWithEmail({
    required String email,
    required String password,
  }) async {
    _ensureConfigured();
    try {
      final credential = await _auth!.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user!;
      final entity = await _loadOrCreateProfile(user);
      await saveFcmToken();
      return entity;
    } on FirebaseAuthException catch (e) {
      throw Exception(_mapAuthError(e));
    }
  }

  @override
  Future<UserEntity> signUpWithEmail({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    _ensureConfigured();
    try {
      final credential = await _auth!.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user!;
      await user.updateDisplayName(name.trim());
      final entity = await _loadOrCreateProfile(
        user,
        fallbackName: name.trim(),
        fallbackPhone: phone.trim(),
      );
      await saveFcmToken();
      return entity;
    } on FirebaseAuthException catch (e) {
      throw Exception(_mapAuthError(e));
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    _ensureConfigured();
    try {
      await _auth!.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw Exception(_mapAuthError(e));
    }
  }

  @override
  Future<void> verifyPhoneNumber({
    required String phoneNumber,
    int? forceResendingToken,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(UserEntity user) onAutoVerified,
    required void Function(String message) onFailed,
  }) async {
    _ensureConfigured();
    await _auth!.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      forceResendingToken: forceResendingToken,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (PhoneAuthCredential credential) async {
        try {
          final result = await _auth!.signInWithCredential(credential);
          if (result.user != null) {
            final entity = await _loadOrCreateProfile(
              result.user!,
              fallbackPhone: phoneNumber,
            );
            await saveFcmToken();
            onAutoVerified(entity);
          }
        } catch (e) {
          onFailed(e.toString());
        }
      },
      verificationFailed: (FirebaseAuthException e) {
        onFailed(_mapAuthError(e));
      },
      codeSent: (String verificationId, int? resendToken) {
        onCodeSent(verificationId, resendToken);
      },
      codeAutoRetrievalTimeout: (_) {},
    );
  }

  @override
  Future<UserEntity> verifyPhoneOtp({
    required String verificationId,
    required String smsCode,
  }) async {
    _ensureConfigured();
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode.trim(),
      );
      final result = await _auth!.signInWithCredential(credential);
      final user = result.user!;
      final entity = await _loadOrCreateProfile(user);
      await saveFcmToken();
      return entity;
    } on FirebaseAuthException catch (e) {
      throw Exception(_mapAuthError(e));
    }
  }

  @override
  Future<void> updateUserLocation({
    required String zone,
    required String area,
  }) async {
    final user = _auth?.currentUser;
    final firestore = _firestore;
    if (user == null || firestore == null) return;
    await firestore.collection('users').doc(user.uid).set({
      'defaultZone': zone,
      'defaultArea': area,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  Future<void> updateProfile({
    required String name,
    required String phone,
  }) async {
    _ensureConfigured();
    final user = _auth!.currentUser;
    if (user == null) {
      throw Exception('No signed-in user');
    }
    await user.updateDisplayName(name.trim());
    await _firestore!.collection('users').doc(user.uid).set({
      'name': name.trim(),
      'phone': phone.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  Future<void> saveFcmToken() async {
    final user = _auth?.currentUser;
    final firestore = _firestore;
    if (user == null || firestore == null) return;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      final tokenFuture = messaging.onRegistered.first.timeout(
        const Duration(seconds: 5),
      );
      await messaging.register();
      final token = await tokenFuture;
      if (token.isNotEmpty) {
        await firestore.collection('users').doc(user.uid).set({
          'fcmToken': token,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('FCM token registration skipped: $e');
    }
  }

  @override
  Future<void> signOut() async {
    await PushNotificationService.syncAdminTopic(false);
    if (_auth != null) {
      await _auth!.signOut();
    }
  }

  String _mapAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'wrong-password':
        return 'Incorrect password.';
      case 'email-already-in-use':
        return 'This email is already registered.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'invalid-phone-number':
        return 'Please enter a valid Egyptian mobile number (+20...).';
      case 'invalid-verification-code':
        return 'The verification code is incorrect.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      default:
        return e.message ?? 'Authentication failed. Please try again.';
    }
  }
}
