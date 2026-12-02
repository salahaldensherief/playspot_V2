import 'dart:io';
import 'package:equatable/equatable.dart';

/// Parameters for updating user profile
class UpdateProfileParams extends Equatable {
  final String name;
  final String phone;
  final String? email;
  final File? avatarFile;

  const UpdateProfileParams({
    required this.name,
    required this.phone,
    this.email,
    this.avatarFile,
  });

  @override
  List<Object?> get props => [name, phone, email, avatarFile?.path];
}
