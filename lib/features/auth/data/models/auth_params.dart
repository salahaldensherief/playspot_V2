import 'package:equatable/equatable.dart';
import 'package:image_picker/image_picker.dart' show XFile;

/// Parameters for creating a new user account
class SignUpParams extends Equatable {
  final String email;
  final String password;
  final String name;
  final String phone;
  final XFile? avatarFile;
  final String? referralCode;

  const SignUpParams({
    required this.email,
    required this.password,
    required this.name,
    required this.phone,
    this.avatarFile,
    this.referralCode,
  });

  @override
  List<Object?> get props => [
    email,
    password,
    name,
    phone,
    avatarFile?.path,
    referralCode,
  ];
}

/// Parameters for completing user profile
class CompleteProfileParams extends Equatable {
  final String userId;
  final String phone;
  final XFile? avatarFile;

  const CompleteProfileParams({
    required this.userId,
    required this.phone,
    this.avatarFile,
  });

  @override
  List<Object?> get props => [userId, phone, avatarFile?.path];
}
