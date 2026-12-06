import 'package:equatable/equatable.dart';
import '../../domain/entities/user_entity.dart';

abstract class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

class AuthInitialState extends AuthState {}

class AuthLoadingState extends AuthState {}

class AuthAuthenticatedState extends AuthState {
  final UserEntity user;

  const AuthAuthenticatedState(this.user);

  @override
  List<Object?> get props => [user];
}

class AuthGuestState extends AuthState {
  const AuthGuestState();
}

class AuthUnauthenticatedState extends AuthState {}

class AuthCodeSentState extends AuthState {
  final String phoneNumber;
  final String verificationId;
  final int? resendToken;

  const AuthCodeSentState({
    required this.phoneNumber,
    required this.verificationId,
    this.resendToken,
  });

  @override
  List<Object?> get props => [phoneNumber, verificationId, resendToken];
}

class AuthErrorState extends AuthState {
  final String message;

  const AuthErrorState(this.message);

  @override
  List<Object?> get props => [message];
}
