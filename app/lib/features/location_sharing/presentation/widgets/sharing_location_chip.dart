import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/location_sharing_bloc.dart';

/// Small "Sharing location" pill for app bars. Hidden when nothing is shared.
class SharingLocationChip extends StatelessWidget {
  const SharingLocationChip({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LocationSharingBloc, LocationSharingState>(
      builder: (context, state) {
        if (state.status == LocationSharingStatus.idle) return const SizedBox.shrink();
        final theme = Theme.of(context);
        final (color, label) = switch (state) {
          LocationSharingState(status: LocationSharingStatus.starting) => (theme.colorScheme.outline, 'Starting GPS'),
          // Indoors a real phone can take a while to get a fix. Before the
          // first point goes out the guest sees nothing, so don't say "Sharing" yet.
          LocationSharingState(isSharing: true, pushError: null, lastSentAt: null) => (
            Colors.orange.shade800,
            'Waiting for GPS',
          ),
          LocationSharingState(isSharing: true, pushError: null) => (Colors.green.shade700, 'Sharing location'),
          LocationSharingState(isSharing: true) => (Colors.orange.shade800, 'Location not sent'),
          _ => (theme.colorScheme.error, 'Location off'),
        };
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Chip(
            avatar: _Dot(color: color, pulsing: state.isSharing && state.pushError == null),
            label: Text(label),
            labelStyle: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12),
            side: BorderSide(color: color),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        );
      },
    );
  }
}

class _Dot extends StatefulWidget {
  const _Dot({required this.color, required this.pulsing});

  final Color color;
  final bool pulsing;

  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_Dot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.pulsing && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.pulsing) {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.3, end: 1).animate(_controller),
      child: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      ),
    );
  }
}
