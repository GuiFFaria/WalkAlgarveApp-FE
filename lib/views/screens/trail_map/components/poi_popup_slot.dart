import 'package:flutter/material.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/poi_info_popup.dart';

/// Where a point's sheet slides in from the bottom of the map.
class PoiPopupSlot extends StatelessWidget {
  const PoiPopupSlot({
    super.key,
    required this.poi,
    required this.visible,
    required this.letter,
    required this.onClose,
    required this.refreshToken,
  });

  final dynamic poi;
  final bool visible;
  final String letter;
  final VoidCallback onClose;
  final Future<bool> Function() refreshToken;

  @override
  Widget build(BuildContext context) {
    // Bounds the sheet to what is left below the status bar.
    return Positioned(
      top: MediaQuery.paddingOf(context).top,
      left: 0,
      right: 0,
      bottom: 0,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: AnimatedSlide(
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
          // A fraction of the sheet's own height, so hidden is fully off screen.
          offset: visible ? Offset.zero : const Offset(0, 1),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 500),
            opacity: visible ? 1 : 0,
            child: poi == null
                ? const SizedBox.shrink()
                : PoiInfoPopup(
                    key: ObjectKey(poi),
                    poi: poi,
                    letter: letter,
                    onClose: onClose,
                    refreshToken: refreshToken,
                  ),
          ),
        ),
      ),
    );
  }
}
