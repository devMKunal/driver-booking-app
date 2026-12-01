import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../core/widgets/loading_view.dart';
import '../bloc/driver_auth_bloc.dart';

/// Phone number, then the OTP, on one screen. When linkDriver passes, the
/// router moves on to My Trips by itself.
class DriverSignInScreen extends StatefulWidget {
  const DriverSignInScreen({super.key});

  @override
  State<DriverSignInScreen> createState() => _DriverSignInScreenState();
}

class _DriverSignInScreenState extends State<DriverSignInScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  late final DriverAuthBloc _auth;

  @override
  void initState() {
    super.initState();
    _auth = context.read<DriverAuthBloc>();
    final phone = _auth.state.phone;
    if (phone != null) _phone.text = phone.replaceFirst('+91', '');
  }

  @override
  void dispose() {
    // The bloc is app-wide, so without this a half done sign-in is still
    // spinning when the driver comes back from the role screen.
    _auth.add(const DriverSignInLeft());
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  void _submitPhone() {
    FocusScope.of(context).unfocus();
    context.read<DriverAuthBloc>().add(DriverPhoneSubmitted(_phone.text));
  }

  void _submitCode() {
    FocusScope.of(context).unfocus();
    context.read<DriverAuthBloc>().add(DriverCodeSubmitted(_code.text));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver sign in'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.canPop() ? context.pop() : context.go(Routes.home),
        ),
      ),
      body: BlocConsumer<DriverAuthBloc, DriverAuthState>(
        listenWhen: (previous, current) =>
            previous.status != current.status && current.status == DriverAuthStatus.codeSent,
        listener: (context, state) => _code.clear(),
        builder: (context, state) {
          // The saved session is still being checked (main() stops waiting
          // after 5 s). Showing the form here is what made a signed in driver
          // see "sign in" and then get thrown into My Trips a moment later.
          if (state.status == DriverAuthStatus.checking) return const LoadingView(message: 'Checking your session');
          final codeStep = state.status == DriverAuthStatus.codeSent;
          return SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Icon(Icons.drive_eta, size: 56, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 16),
                if (codeStep)
                  _CodeStep(controller: _code, state: state, onSubmit: _submitCode)
                else
                  _PhoneStep(controller: _phone, state: state, onSubmit: _submitPhone),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PhoneStep extends StatelessWidget {
  const _PhoneStep({required this.controller, required this.state, required this.onSubmit});

  final TextEditingController controller;
  final DriverAuthState state;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Sign in with your phone', style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(
          'Use the number your account was set up with. We send you a 6 digit code.',
          style: theme.textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        TextField(
          controller: controller,
          enabled: !state.busy,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.telephoneNumberNational],
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d+ ]')), LengthLimitingTextInputFormatter(15)],
          decoration: InputDecoration(labelText: 'Mobile number', prefixText: '+91 '),
          onSubmitted: (_) => onSubmit(),
        ),
        const SizedBox(height: 16),
        _ErrorCard(message: state.error),
        _BusyButton(busy: state.busy, label: 'Send code', onPressed: onSubmit),
        const SizedBox(height: 24),
        Text(
          'Demo drivers: 99999 00001 and 99999 00002, code 123456.',
          style: theme.textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _CodeStep extends StatelessWidget {
  const _CodeStep({required this.controller, required this.state, required this.onSubmit});

  final TextEditingController controller;
  final DriverAuthState state;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bloc = context.read<DriverAuthBloc>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Enter the code', style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text('Sent to ${state.phone ?? 'your phone'}', style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
        const SizedBox(height: 24),
        TextField(
          controller: controller,
          enabled: !state.busy,
          autofocus: true,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(letterSpacing: 8),
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          decoration: const InputDecoration(hintText: '······'),
          onChanged: (value) {
            if (value.length == 6) onSubmit();
          },
          onSubmitted: (_) => onSubmit(),
        ),
        const SizedBox(height: 16),
        _ErrorCard(message: state.error),
        _BusyButton(busy: state.busy, label: 'Verify', onPressed: onSubmit),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: state.busy ? null : () => bloc.add(const DriverPhoneEditRequested()),
              child: const Text('Change number'),
            ),
            TextButton(
              onPressed: state.busy ? null : () => bloc.add(const DriverCodeResendRequested()),
              child: const Text('Resend code'),
            ),
          ],
        ),
      ],
    );
  }
}

/// Errors go in a card, not under the field: after the OTP a failure from
/// linkDriver lands back on the phone step, and a field hint was too easy to miss.
class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final text = message;
    if (text == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.errorContainer,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, color: scheme.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: SelectableText(text, style: TextStyle(color: scheme.onErrorContainer)),
            ),
          ],
        ),
      ),
    );
  }
}

class _BusyButton extends StatelessWidget {
  const _BusyButton({required this.busy, required this.label, required this.onPressed});

  final bool busy;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: busy ? null : onPressed,
      child: busy
          ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
          : Text(label),
    );
  }
}
