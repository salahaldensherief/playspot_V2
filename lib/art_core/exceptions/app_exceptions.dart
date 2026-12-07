class AppException implements Exception {
  final String message;
  final String? code;

  const AppException(this.message, {this.code});

  @override
  String toString() =>
      'AppException: $message ${code != null ? '(code: $code)' : ''}';
}

// ─── Auth Exceptions ──────────────────────────────────────────
class EmailAlreadyInUseException extends AppException {
  const EmailAlreadyInUseException()
    : super('Email already in use', code: 'email_already_in_use');
}

class InvalidCredentialsException extends AppException {
  const InvalidCredentialsException()
    : super('Invalid email or password', code: 'invalid_credentials');
}

class UserNotFoundException extends AppException {
  const UserNotFoundException()
    : super('User not found', code: 'user_not_found');
}

class GoogleSignInCancelledException extends AppException {
  const GoogleSignInCancelledException()
    : super('Google sign in cancelled', code: 'google_cancelled');
}

class FacebookSignInCancelledException extends AppException {
  const FacebookSignInCancelledException()
    : super('Facebook sign in cancelled', code: 'facebook_cancelled');
}

class OAuthCancelledException extends AppException {
  const OAuthCancelledException([super.message = 'Sign in was cancelled'])
    : super(code: 'oauth_cancelled');
}

class OAuthProviderException extends AppException {
  const OAuthProviderException(
    super.message, {
    super.code = 'oauth_provider_error',
  });
}

class OAuthTimeoutException extends AppException {
  const OAuthTimeoutException([
    super.message = 'Sign in timed out. Please try again.',
  ]) : super(code: 'oauth_timeout');
}

class OAuthBrowserUnavailableException extends AppException {
  const OAuthBrowserUnavailableException([
    super.message = 'Could not open browser for sign in',
  ]) : super(code: 'oauth_browser_unavailable');
}

class ProfileInitializationException extends AppException {
  final Object? cause;

  const ProfileInitializationException(
    super.message, {
    this.cause,
    super.code = 'profile_initialization_failed',
  });
}

class NetworkException extends AppException {
  const NetworkException()
    : super('No internet connection', code: 'network_error');
}

class ServerException extends AppException {
  const ServerException([super.message = 'Server error'])
    : super(code: 'server_error');
}

class UnknownException extends AppException {
  const UnknownException([super.message = 'Something went wrong'])
    : super(code: 'unknown');
}
