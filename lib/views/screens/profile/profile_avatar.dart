import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// The profile picture, with a spinner while it uploads and a camera button.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.file,
    required this.url,
    required this.imageKey,
    required this.uploading,
    required this.onPick,
    required this.onImageError,
  });

  /// Shown until, or instead of, the one at [url].
  final File? file;
  final String? url;

  /// Changes when the image must load again, so one account's never carries
  /// over to another.
  final Object imageKey;
  final bool uploading;
  final VoidCallback onPick;
  final VoidCallback onImageError;

  Widget _picture() {
    final file = this.file;
    final Widget fallback = file != null
        ? Image.file(file, fit: BoxFit.cover)
        : Image.asset(
            "assets/images/profile_placeholder.jpg",
            fit: BoxFit.cover,
          );
    final url = this.url;

    return ClipOval(
      child: SizedBox.square(
        dimension: 120,
        child: url == null
            ? fallback
            : CachedNetworkImage(
                key: ValueKey(imageKey),
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, __) => fallback,
                errorWidget: (_, __, ___) {
                  onImageError();
                  return fallback;
                },
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        CircleAvatar(
          radius: 60,
          backgroundColor: Colors.grey.shade300,
          child: _picture(),
        ),
        if (uploading)
          const Positioned.fill(child: CircularProgressIndicator()),
        Positioned(
          bottom: 0,
          right: 4,
          child: GestureDetector(
            onTap: onPick,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.teal,
              ),
              child: const Icon(
                Icons.camera_alt,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
