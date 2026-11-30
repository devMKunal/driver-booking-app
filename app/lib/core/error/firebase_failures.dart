import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import 'failure.dart';

Failure failureFromFunctions(FirebaseFunctionsException e) {
  final message = e.message;
  switch (e.code) {
    case 'invalid-argument':
      return ValidationFailure(_fieldErrors(e.details), message ?? 'Some fields need a fix.');
    case 'unavailable':
    case 'deadline-exceeded':
      return const NetworkFailure();
    case 'not-found':
      return NotFoundFailure(message ?? "Couldn't find that.");
    case 'permission-denied':
    case 'unauthenticated':
      return PermissionFailure(message ?? "You don't have access to this.");
    case 'failed-precondition':
      return ConflictFailure(message ?? 'That action is not allowed right now.');
    default:
      return const ServerFailure();
  }
}

Failure failureFromFirestore(FirebaseException e) {
  switch (e.code) {
    case 'unavailable':
    case 'deadline-exceeded':
      return const NetworkFailure();
    case 'permission-denied':
      return const PermissionFailure();
    case 'not-found':
      return const NotFoundFailure();
    default:
      return const ServerFailure();
  }
}

// createBooking sends { fields: { guestPhone: "...", ... } } with invalid-argument.
Map<String, String> _fieldErrors(Object? details) {
  if (details is! Map) return const {};
  final fields = details['fields'];
  if (fields is! Map) return const {};
  return {
    for (final entry in fields.entries)
      if (entry.key is String && entry.value is String) entry.key as String: entry.value as String,
  };
}
