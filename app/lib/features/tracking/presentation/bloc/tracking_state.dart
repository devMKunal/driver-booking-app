part of 'tracking_bloc.dart';

enum TrackingView { loading, ready, noSavedBooking, notFound, failure }

class TrackingState extends Equatable {
  const TrackingState({this.view = TrackingView.loading, this.trackingToken, this.trip, this.message});

  final TrackingView view;
  final String? trackingToken;
  final TrackedTrip? trip;

  /// On [TrackingView.failure] with a [trip], the screen keeps the last data
  /// and shows this in a banner.
  final String? message;

  @override
  List<Object?> get props => [view, trackingToken, trip, message];
}
