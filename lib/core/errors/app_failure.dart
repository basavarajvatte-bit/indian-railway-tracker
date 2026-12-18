/// Typed failures. Screens map these to human messages; nothing user-facing is
/// built by concatenating exception text.
abstract class AppFailure implements Exception {
  const AppFailure(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// The device has no usable connection.
class NetworkFailure extends AppFailure {
  const NetworkFailure([super.message = 'No network connection']);
}

/// The backend or the upstream provider returned an error.
class ServerFailure extends AppFailure {
  const ServerFailure(super.message, {this.statusCode});

  final int? statusCode;
}

/// A quota or rate limit was hit, ours or the provider's.
class RateLimitedFailure extends AppFailure {
  const RateLimitedFailure(super.message, {this.retryAfter});

  final Duration? retryAfter;
}

/// The user typed something that cannot be a valid request.
class InvalidInputFailure extends AppFailure {
  const InvalidInputFailure(super.message);
}

/// We have no authorised source for this information. This is not an error to
/// be hidden: it is the honest state of the feature.
class DataUnavailableFailure extends AppFailure {
  const DataUnavailableFailure(super.message, {this.sourceHint});

  /// The official channel a user can check instead.
  final String? sourceHint;
}
