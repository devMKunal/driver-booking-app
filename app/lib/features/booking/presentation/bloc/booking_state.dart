part of 'booking_bloc.dart';

enum SubmitStatus { idle, submitting, success, failure }

class BookingState extends Equatable {
  const BookingState({
    this.name = '',
    this.phone = '',
    this.pickup,
    this.drop,
    this.pickupAt,
    this.errors = const {},
    this.showErrors = false,
    this.submitStatus = SubmitStatus.idle,
    this.submitError,
    this.confirmation,
    this.requestId,
  });

  final String name;
  final String phone;
  final Place? pickup;
  final Place? drop;
  final DateTime? pickupAt;

  final Map<BookingField, String> errors;

  /// Errors stay hidden until the first submit, so the guest isn't shouted at
  /// while still typing.
  final bool showErrors;

  final SubmitStatus submitStatus;
  final String? submitError;
  final BookingConfirmation? confirmation;

  /// Set on the first submit and reused when Book is tapped again after a
  /// failure. Cleared when the form changes, since that's a new booking.
  final String? requestId;

  bool get isSubmitting => submitStatus == SubmitStatus.submitting;

  String? errorFor(BookingField field) => showErrors ? errors[field] : null;

  BookingState copyWith({
    String? name,
    String? phone,
    Place? pickup,
    Place? drop,
    DateTime? pickupAt,
    Map<BookingField, String>? errors,
    bool? showErrors,
    SubmitStatus? submitStatus,
    String? Function()? submitError,
    BookingConfirmation? confirmation,
    String? Function()? requestId,
  }) {
    return BookingState(
      name: name ?? this.name,
      phone: phone ?? this.phone,
      pickup: pickup ?? this.pickup,
      drop: drop ?? this.drop,
      pickupAt: pickupAt ?? this.pickupAt,
      errors: errors ?? this.errors,
      showErrors: showErrors ?? this.showErrors,
      submitStatus: submitStatus ?? this.submitStatus,
      submitError: submitError != null ? submitError() : this.submitError,
      confirmation: confirmation ?? this.confirmation,
      requestId: requestId != null ? requestId() : this.requestId,
    );
  }

  @override
  List<Object?> get props => [
    name,
    phone,
    pickup,
    drop,
    pickupAt,
    errors,
    showErrors,
    submitStatus,
    submitError,
    confirmation,
    requestId,
  ];
}
