import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  final AuthRepository _authRepository;
  StreamSubscription<UserEntity?>? _authSub;

  AuthCubit(this._authRepository) : super(AuthInitialState()) {
    _listenToAuthChanges();
  }

  void _listenToAuthChanges() {
    _authSub = _authRepository.authStateChanges.listen((user) {
      if (user != null) {
        emit(AuthAuthenticatedState(user));
      } else if (state is! AuthGuestState) {
        emit(AuthUnauthenticatedState());
      }
    });
  }

  UserEntity? get currentUser {
    final current = state;
    if (current is AuthAuthenticatedState) {
      return current.user;
    }
    return _authRepository.currentUser;
  }

  bool get isLoggedIn => state is AuthAuthenticatedState;

  void continueAsGuest() {
    emit(const AuthGuestState());
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    emit(AuthLoadingState());
    try {
      final user = await _authRepository.signInWithEmail(
        email: email,
        password: password,
      );
      emit(AuthAuthenticatedState(user));
    } catch (e) {
      emit(AuthErrorState(_cleanError(e)));
    }
  }

  Future<void> signUpWithEmail({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    emit(AuthLoadingState());
    try {
      final user = await _authRepository.signUpWithEmail(
        name: name,
        email: email,
        phone: phone,
        password: password,
      );
      emit(AuthAuthenticatedState(user));
    } catch (e) {
      emit(AuthErrorState(_cleanError(e)));
    }
  }

  Future<String?> sendPasswordReset(String email) async {
    try {
      await _authRepository.sendPasswordResetEmail(email);
      return null;
    } catch (e) {
      return _cleanError(e);
    }
  }

  Future<void> sendPhoneOtp({
    required String phoneNumber,
    int? resendToken,
  }) async {
    emit(AuthLoadingState());
    try {
      await _authRepository.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        forceResendingToken: resendToken,
        onCodeSent: (verificationId, token) {
          emit(
            AuthCodeSentState(
              phoneNumber: phoneNumber,
              verificationId: verificationId,
              resendToken: token,
            ),
          );
        },
        onAutoVerified: (user) {
          emit(AuthAuthenticatedState(user));
        },
        onFailed: (message) {
          emit(AuthErrorState(message));
        },
      );
    } catch (e) {
      emit(AuthErrorState(_cleanError(e)));
    }
  }

  Future<void> verifyPhoneOtp({
    required String verificationId,
    required String smsCode,
  }) async {
    emit(AuthLoadingState());
    try {
      final user = await _authRepository.verifyPhoneOtp(
        verificationId: verificationId,
        smsCode: smsCode,
      );
      emit(AuthAuthenticatedState(user));
    } catch (e) {
      emit(AuthErrorState(_cleanError(e)));
    }
  }

  Future<void> updateLocation({
    required String zone,
    required String area,
  }) async {
    await _authRepository.updateUserLocation(zone: zone, area: area);
    final current = state;
    if (current is AuthAuthenticatedState) {
      emit(
        AuthAuthenticatedState(
          current.user.copyWith(defaultZone: zone, defaultArea: area),
        ),
      );
    }
  }

  Future<String?> updateProfile({
    required String name,
    required String phone,
  }) async {
    try {
      await _authRepository.updateProfile(name: name, phone: phone);
      final current = state;
      if (current is AuthAuthenticatedState) {
        emit(
          AuthAuthenticatedState(
            current.user.copyWith(name: name.trim(), phone: phone.trim()),
          ),
        );
      }
      return null;
    } catch (e) {
      return _cleanError(e);
    }
  }

  Future<void> signOut() async {
    await _authRepository.signOut();
    emit(AuthUnauthenticatedState());
  }

  String _cleanError(Object error) {
    return error.toString().replaceFirst('Exception: ', '');
  }

  @override
  Future<void> close() {
    _authSub?.cancel();
    return super.close();
  }
}
