import 'package:flutter/material.dart';

/// The imagery credit, kept to one line until tapped for the full list of names,
/// as Esri allows on small screens.
class MapAttribution extends StatefulWidget {
  final String text;

  const MapAttribution({super.key, required this.text});

  @override
  State<MapAttribution> createState() => _MapAttributionState();
}

class _MapAttributionState extends State<MapAttribution> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => setState(() => _expanded = !_expanded),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          widget.text,
          maxLines: _expanded ? null : 1,
          overflow: _expanded ? null : TextOverflow.ellipsis,
          textAlign: TextAlign.right,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: Colors.white, fontSize: 12),
        ),
      ),
    );
  }
}
