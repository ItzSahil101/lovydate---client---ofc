import 'package:flutter/material.dart';

/// Images only capture pan/zoom gestures after leaving the conversation list.
class ChatImageViewer extends StatelessWidget {
  final ImageProvider image;
  final String senderName;
  final String time;

  const ChatImageViewer({
    super.key,
    required this.image,
    required this.senderName,
    required this.time,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: IconButton(
          tooltip: 'Close photo',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(senderName, style: const TextStyle(fontSize: 16)),
            if (time.isNotEmpty)
              Text(
                time,
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
          ],
        ),
      ),
      body: SafeArea(
        child: InteractiveViewer(
          key: const ValueKey('chat-photo-zoom'),
          minScale: 1,
          maxScale: 5,
          child: SizedBox.expand(
            child: Image(
              image: image,
              fit: BoxFit.contain,
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
              errorBuilder: (_, _, _) => const Center(
                child: Text(
                  'Photo could not be loaded',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
