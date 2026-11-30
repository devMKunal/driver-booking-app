import 'package:equatable/equatable.dart';

sealed class Failure extends Equatable {
  const Failure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

class NetworkFailure extends Failure {
  const NetworkFailure([super.message = "Can't reach the server. Check your connection and try again."]);
}

class ValidationFailure extends Failure {
  const ValidationFailure(this.fields, [super.message = 'Some fields need a fix.']);

  /// Field name as the backend sends it, mapped to a message.
  final Map<String, String> fields;

  @override
  List<Object?> get props => [message, fields];
}

class NotFoundFailure extends Failure {
  const NotFoundFailure([super.message = "Couldn't find that."]);
}

class PermissionFailure extends Failure {
  const PermissionFailure([super.message = "You don't have access to this."]);
}

class ConflictFailure extends Failure {
  const ConflictFailure([super.message = 'That action is not allowed right now.']);
}

class ServerFailure extends Failure {
  const ServerFailure([super.message = 'Something went wrong. Please try again.']);
}
