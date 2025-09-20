import 'package:flutter/material.dart';

class FullPostPage extends StatelessWidget {
  final String title;
  final String description;
  final String imageUrl;
  final String displayName;
  final String avatarUrl;
  final String location;

  const FullPostPage({
    super.key,
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.displayName,
    required this.avatarUrl,
    required this.location,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Post"),
        backgroundColor: Colors.redAccent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Centered profile picture
              CircleAvatar(
                radius: 40,
                backgroundImage: avatarUrl.isNotEmpty
                    ? NetworkImage(avatarUrl)
                    : null,
                child: avatarUrl.isEmpty
                    ? const Icon(Icons.person, size: 40)
                    : null,
              ),
              const SizedBox(height: 8),
              // Display name
              Text(
                displayName,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 16),
              // Title
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (location.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    "📍 $location",
                    style: const TextStyle(color: Colors.grey),
                  ),
                ),
              const SizedBox(height: 16),
              // Description
              Text(
                description,
                style: const TextStyle(fontSize: 16),
                textAlign: TextAlign.left,
              ),
              const SizedBox(height: 16),
              // Image
              if (imageUrl.isNotEmpty)
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 900, // maximum width for the image
                      maxHeight: 1600, // optional max height
                    ),
                    child: Image.network(
                      imageUrl,
                      fit: BoxFit.contain, // keeps aspect ratio
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
