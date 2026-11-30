import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../domain/tracking_token.dart';

/// Where a guest pastes a token someone shared with them. No bloc here: it's
/// one text field, and the tracking screen does the real work.
class TrackTokenScreen extends StatefulWidget {
  const TrackTokenScreen({super.key});

  @override
  State<TrackTokenScreen> createState() => _TrackTokenScreenState();
}

class _TrackTokenScreenState extends State<TrackTokenScreen> {
  final _token = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || !mounted) return;
    setState(() {
      _token.text = extractTrackingToken(text);
      _error = null;
    });
  }

  void _submit() {
    // Long-press paste skips _paste, so the whole shared message can land here too.
    final token = extractTrackingToken(_token.text);
    final error = trackingTokenError(token);
    setState(() => _error = error);
    if (error != null) return;
    context.push(Routes.track(token));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Track a booking')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Icon(Icons.share_location, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              'Paste the tracking token you got when the booking was made.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _token,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.go,
              onSubmitted: (_) => _submit(),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              style: const TextStyle(fontFamily: 'monospace'),
              decoration: InputDecoration(
                labelText: 'Tracking token',
                errorText: _error,
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(tooltip: 'Paste', icon: const Icon(Icons.content_paste), onPressed: _paste),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(onPressed: _submit, icon: const Icon(Icons.my_location), label: const Text('Track')),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => context.push(Routes.trackLast),
              icon: const Icon(Icons.history),
              label: const Text('Track my last booking instead'),
            ),
          ],
        ),
      ),
    );
  }
}
