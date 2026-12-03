import 'package:flutter/material.dart';

Widget buildPlatformVideoPlayer({
  required String videoUrl,
  String? posterUrl,
  bool autoPlay = false,
  bool showControls = true,
  double borderRadius = 18,
}) {
  return Container(
    color: Colors.black,
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.play_circle_fill_rounded, size: 48, color: Colors.white),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            videoUrl,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11.5, color: Colors.white70),
          ),
        ),
      ],
    ),
  );
}

void openExternalMediaUrl(String url) {}
