import 'package:equatable/equatable.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:playspot/features/auth/data/models/user_model.dart';

enum EditProfileStatus {
  initial,
  loading,
  success,
  locationUpdated,
  error,
  accountDeleted,
}

class EditProfileState extends Equatable {
  final EditProfileStatus status;
  final UserModel? user;
  final XFile? avatarFile;
  final String? errorMessage;

  const EditProfileState({
    this.status = EditProfileStatus.initial,
    this.user,
    this.avatarFile,
    this.errorMessage,
  });

  EditProfileState copyWith({
    EditProfileStatus? status,
    UserModel? user,
    XFile? avatarFile,
    bool clearAvatarFile = false,
    String? errorMessage,
  }) {
    return EditProfileState(
      status: status ?? this.status,
      user: user ?? this.user,
      avatarFile: clearAvatarFile ? null : (avatarFile ?? this.avatarFile),
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    user,
    avatarFile?.path,
    errorMessage,
  ];
}
