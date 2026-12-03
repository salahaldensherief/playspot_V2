import 'package:equatable/equatable.dart';
import 'package:image_picker/image_picker.dart' show XFile;

/// Parameters for updating user profile
class UpdateProfileParams extends Equatable {
  final String name;
  final String phone;
  final String? email;
  final XFile? avatarFile;

  const UpdateProfileParams({
    required this.name,
    required this.phone,
    this.email,
    this.avatarFile,
  });

  @override
  List<Object?> get props => [name, phone, email, avatarFile?.path];
}
