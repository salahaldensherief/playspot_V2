import 'package:equatable/equatable.dart';
import 'package:playspot/features/booking/domain/entities/booking_price_quote.dart';

abstract class Failure extends Equatable {
  final String message;
  const Failure(this.message);

  @override
  List<Object?> get props => [message];
}

class ServerFailure extends Failure {
  final String? code;
  const ServerFailure(super.message, {this.code});

  @override
  List<Object?> get props => [message, code];
}

class NetworkFailure extends Failure {
  const NetworkFailure(super.message);
}

class AuthFailure extends Failure {
  final String? code;
  const AuthFailure(super.message, {this.code});

  @override
  List<Object?> get props => [message, code];
}

class CacheFailure extends Failure {
  const CacheFailure(super.message);
}

/// Q-02: Typed Postgrest / SQLSTATE failure subclasses
class BookingConflictFailure extends ServerFailure {
  const BookingConflictFailure(super.message, {super.code});
}

class DuplicateRecordFailure extends ServerFailure {
  const DuplicateRecordFailure(super.message, {super.code});
}

class ForeignKeyFailure extends ServerFailure {
  const ForeignKeyFailure(super.message, {super.code});
}

class ValidationFailure extends ServerFailure {
  const ValidationFailure(super.message, {super.code});
}

class NotFoundFailure extends ServerFailure {
  const NotFoundFailure(super.message, {super.code});
}

class StateConflictFailure extends ServerFailure {
  const StateConflictFailure(super.message, {super.code});
}

class PermissionDeniedFailure extends AuthFailure {
  const PermissionDeniedFailure(super.message, {super.code});
}

class SessionExpiredFailure extends AuthFailure {
  const SessionExpiredFailure(super.message, {super.code});
}

class UnknownSupabaseFailure extends ServerFailure {
  const UnknownSupabaseFailure(super.message, {super.code});
}

class PriceChangedFailure extends Failure {
  final double oldPrice;
  final double newPrice;
  final BookingPriceQuote? newQuote;

  const PriceChangedFailure({
    required String message,
    required this.oldPrice,
    required this.newPrice,
    this.newQuote,
  }) : super(message);

  @override
  List<Object?> get props => [message, oldPrice, newPrice, newQuote];
}

class CanteenOutOfStockFailure extends Failure {
  final List<dynamic> unavailableItems;

  const CanteenOutOfStockFailure({
    required String message,
    this.unavailableItems = const [],
  }) : super(message);

  @override
  List<Object> get props => [message, unavailableItems];
}
