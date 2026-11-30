import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/domain/place.dart';
import '../../../../core/format.dart';
import '../../domain/booking_validator.dart';
import '../bloc/booking_bloc.dart';
import 'map_picker_screen.dart';

class BookingFormScreen extends StatefulWidget {
  const BookingFormScreen({super.key});

  @override
  State<BookingFormScreen> createState() => _BookingFormScreenState();
}

class _BookingFormScreenState extends State<BookingFormScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickPlace(PlaceKind kind) async {
    final bloc = context.read<BookingBloc>();
    final state = bloc.state;
    final args = MapPickerArgs(
      kind: kind,
      initial: kind == PlaceKind.pickup ? state.pickup : state.drop,
      other: kind == PlaceKind.pickup ? state.drop : state.pickup,
    );
    final place = await context.push<Place>(Routes.pickPlace, extra: args);
    if (place == null) return;
    bloc.add(kind == PlaceKind.pickup ? BookingPickupChanged(place) : BookingDropChanged(place));
  }

  Future<void> _pickDateTime() async {
    final bloc = context.read<BookingBloc>();
    final now = DateTime.now();
    final current = bloc.state.pickupAt ?? now.add(const Duration(minutes: 15));

    final date = await showDatePicker(
      context: context,
      initialDate: current.isBefore(now) ? now : current,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(BookingValidator.maxAhead),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(current));
    if (time == null) return;

    bloc.add(BookingPickupAtChanged(DateTime(date.year, date.month, date.day, time.hour, time.minute)));
  }

  void _onStateChange(BuildContext context, BookingState state) {
    final confirmation = state.confirmation;
    if (state.submitStatus == SubmitStatus.success && confirmation != null) {
      context.go(Routes.track(confirmation.trackingToken));
    } else if (state.submitStatus == SubmitStatus.failure && state.submitError != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(state.submitError!)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<BookingBloc, BookingState>(
      listenWhen: (prev, next) => prev.submitStatus != next.submitStatus,
      listener: _onStateChange,
      // AbsorbPointer below doesn't stop system back. Leaving mid-call loses
      // the reply, and with it the tracking token of a booking that was made.
      child: BlocSelector<BookingBloc, BookingState, bool>(
        selector: (state) => state.isSubmitting,
        builder: (context, submitting) => PopScope(canPop: !submitting, child: _form()),
      ),
    );
  }

  Widget _form() {
    return Scaffold(
      appBar: AppBar(title: const Text('Book a driver')),
      body: BlocBuilder<BookingBloc, BookingState>(
        builder: (context, state) {
          final bloc = context.read<BookingBloc>();
          return AbsorbPointer(
            absorbing: state.isSubmitting,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _name,
                  onChanged: (value) => bloc.add(BookingNameChanged(value)),
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'Your name',
                    prefixIcon: const Icon(Icons.person_outline),
                    errorText: state.errorFor(BookingField.guestName),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _phone,
                  onChanged: (value) => bloc.add(BookingPhoneChanged(value)),
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: 'Mobile number',
                    prefixIcon: const Icon(Icons.phone_outlined),
                    prefixText: '+91 ',
                    errorText: state.errorFor(BookingField.guestPhone),
                  ),
                ),
                const SizedBox(height: 16),
                _PickerField(
                  label: 'Pickup',
                  icon: Icons.trip_origin,
                  value: state.pickup?.label,
                  placeholder: 'Choose on map',
                  error: state.errorFor(BookingField.pickup),
                  onTap: () => _pickPlace(PlaceKind.pickup),
                ),
                const SizedBox(height: 16),
                _PickerField(
                  label: 'Drop',
                  icon: Icons.place_outlined,
                  value: state.drop?.label,
                  placeholder: 'Choose on map',
                  error: state.errorFor(BookingField.drop),
                  onTap: () => _pickPlace(PlaceKind.drop),
                ),
                const SizedBox(height: 16),
                _PickerField(
                  label: 'Pickup date and time',
                  icon: Icons.schedule,
                  value: state.pickupAt == null ? null : formatDateTime(state.pickupAt!),
                  placeholder: 'Choose date and time',
                  error: state.errorFor(BookingField.pickupAt),
                  onTap: _pickDateTime,
                ),
                const SizedBox(height: 32),
                FilledButton(
                  onPressed: state.isSubmitting ? null : () => bloc.add(const BookingSubmitted()),
                  child: state.isSubmitting
                      ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                      : const Text('Book driver'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.icon,
    required this.value,
    required this.placeholder,
    required this.error,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final String? value;
  final String placeholder;
  final String? error;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          suffixIcon: const Icon(Icons.chevron_right),
          errorText: error,
        ),
        child: Text(
          value ?? placeholder,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: value == null
              ? theme.textTheme.bodyLarge?.copyWith(color: theme.hintColor)
              : theme.textTheme.bodyLarge,
        ),
      ),
    );
  }
}
