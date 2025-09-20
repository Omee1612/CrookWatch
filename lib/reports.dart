import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'FullPostPage.dart';
import 'CommentsPage.dart';

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Crook Reports"),
        backgroundColor: Colors.redAccent,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('crime_reports')
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text("Error loading reports"));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return const Center(
              child: Text(
                "🚨 No reports yet.\nBe the first to report!",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
              ),
            );
          }

          final currentUser = FirebaseAuth.instance.currentUser;

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final title = data['title'] ?? 'Untitled';
              final description = data['description'] ?? '';
              final location = data['location'] ?? '';
              final imageUrl = data['imageUrl'] ?? '';
              final userEmail = data['userEmail'] ?? '';
              final upvotes = (data['upvotes'] ?? 0) as int;
              final downvotes = (data['downvotes'] ?? 0) as int;
              final votes = Map<String, int>.from(data['votes'] ?? {});
              final currentUser = FirebaseAuth.instance.currentUser;
              final userVote = votes[currentUser?.uid] ?? 0;

              return FutureBuilder<DocumentSnapshot>(
                future: FirebaseFirestore.instance
                    .collection('users')
                    .doc(data['userId'])
                    .get(),
                builder: (context, userSnapshot) {
                  String displayName = userEmail;
                  String avatarUrl = '';
                  if (userSnapshot.hasData && userSnapshot.data!.exists) {
                    final userData =
                        userSnapshot.data!.data() as Map<String, dynamic>;
                    displayName = userData['name'] ?? userEmail;
                    avatarUrl = userData['profileImage'] ?? '';
                  }

                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FullPostPage(
                            title: title,
                            description: description,
                            imageUrl: imageUrl,
                            displayName: displayName,
                            avatarUrl: avatarUrl,
                            location: location,
                          ),
                        ),
                      );
                    },
                    child: Card(
                      margin: const EdgeInsets.all(8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Small avatar + name
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 14,
                                  backgroundImage: avatarUrl.isNotEmpty
                                      ? NetworkImage(avatarUrl)
                                      : null,
                                  child: avatarUrl.isEmpty
                                      ? const Icon(Icons.person, size: 14)
                                      : null,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  displayName,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 20,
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
                            const SizedBox(height: 4),
                            Text(description),
                            if (imageUrl.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth:
                                          550, // smaller width for preview
                                      maxHeight: 550,
                                    ),
                                    child: Image.network(
                                      imageUrl,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              ),
                            // Voting and comments
                            Row(
                              children: [
                                IconButton(
                                  icon: Icon(
                                    Icons.thumb_up_alt_outlined,
                                    color: userVote == 1 ? Colors.green : null,
                                  ),
                                  onPressed: () => _vote(docs[index].id, true),
                                ),
                                Text(upvotes.toString()),
                                const SizedBox(width: 16),
                                IconButton(
                                  icon: Icon(
                                    Icons.thumb_down_alt_outlined,
                                    color: userVote == -1 ? Colors.red : null,
                                  ),
                                  onPressed: () => _vote(docs[index].id, false),
                                ),
                                Text(downvotes.toString()),
                                const Spacer(),
                                TextButton(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => CommentsPage(
                                          reportId: docs[index].id,
                                          reportTitle: title,
                                        ),
                                      ),
                                    );
                                  },
                                  child: const Text("View Comments"),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openAddReportDialog(context),
        backgroundColor: Colors.redAccent,
        child: const Icon(Icons.add),
      ),
    );
  }

  Future<void> _openFullPost(
    BuildContext context,
    Map<String, dynamic> data,
  ) async {
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(data['userId'])
        .get();

    String displayName = data['userEmail'] ?? '';
    String avatarUrl = '';
    if (userDoc.exists) {
      final userData = userDoc.data() as Map<String, dynamic>;
      displayName = userData['name'] ?? displayName;
      avatarUrl = userData['profileImage'] ?? '';
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullPostPage(
          title: data['title'] ?? '',
          description: data['description'] ?? '',
          imageUrl: data['imageUrl'] ?? '',
          displayName: displayName,
          avatarUrl: avatarUrl,
          location: data['location'] ?? '',
        ),
      ),
    );
  }

  void _vote(String docId, bool isUpvote) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final docRef = FirebaseFirestore.instance
        .collection('crime_reports')
        .doc(docId);

    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) return;

      final currentData = snapshot.data()!;
      final votes = Map<String, int>.from(currentData['votes'] ?? {});
      final uid = user.uid;

      if (votes[uid] == (isUpvote ? 1 : -1)) return;

      int upvotes = (currentData['upvotes'] ?? 0) as int;
      int downvotes = (currentData['downvotes'] ?? 0) as int;

      if (votes.containsKey(uid)) {
        if (votes[uid] == 1) upvotes -= 1;
        if (votes[uid] == -1) downvotes -= 1;
      }

      if (isUpvote)
        upvotes += 1;
      else
        downvotes += 1;

      votes[uid] = isUpvote ? 1 : -1;

      transaction.update(docRef, {
        'upvotes': upvotes,
        'downvotes': downvotes,
        'votes': votes,
      });
    });
  }

  void _openAddReportDialog(BuildContext context) {
    final titleController = TextEditingController();
    final descController = TextEditingController();
    final locationController = TextEditingController();
    XFile? pickedImage;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text("Report Crime"),
          content: SingleChildScrollView(
            child: Column(
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(labelText: "Title"),
                ),
                TextField(
                  controller: descController,
                  decoration: const InputDecoration(labelText: "Description"),
                  maxLines: 3,
                ),
                TextField(
                  controller: locationController,
                  decoration: const InputDecoration(labelText: "Location"),
                ),
                const SizedBox(height: 8),
                if (pickedImage != null)
                  FutureBuilder<Uint8List>(
                    future: pickedImage!.readAsBytes(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const SizedBox(
                          height: 150,
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      if (!snapshot.hasData) return const SizedBox.shrink();
                      return Image.memory(snapshot.data!, height: 150);
                    },
                  ),
                TextButton.icon(
                  onPressed: () async {
                    final picker = ImagePicker();
                    final XFile? image = await picker.pickImage(
                      source: ImageSource.gallery,
                    );
                    if (image != null) {
                      setState(() {
                        pickedImage = image;
                      });
                    }
                  },
                  icon: const Icon(Icons.image),
                  label: const Text("Add Image (optional)"),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () async {
                final user = FirebaseAuth.instance.currentUser;
                if (user == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("You must be logged in to post."),
                    ),
                  );
                  return;
                }

                String imageUrl = '';
                if (pickedImage != null) {
                  imageUrl = await _uploadToCloudinary(pickedImage!);
                }

                try {
                  await FirebaseFirestore.instance
                      .collection('crime_reports')
                      .add({
                        'title': titleController.text.trim(),
                        'description': descController.text.trim(),
                        'location': locationController.text.trim(),
                        'imageUrl': imageUrl,
                        'timestamp': FieldValue.serverTimestamp(),
                        'userId': user.uid,
                        'userEmail': user.email ?? '',
                        'upvotes': 0,
                        'downvotes': 0,
                        'votes': {},
                      });
                  Navigator.pop(context);
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to post report: $e')),
                  );
                }
              },
              child: const Text("Post"),
            ),
          ],
        ),
      ),
    );
  }

  Future<String> _uploadToCloudinary(XFile image) async {
    const cloudName = 'dcjlmdsdn';
    const uploadPreset = 'crookwatch';

    final url = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
    );

    final request = http.MultipartRequest('POST', url)
      ..fields['upload_preset'] = uploadPreset
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          await image.readAsBytes(),
          filename: image.name,
        ),
      );

    final response = await request.send();
    final resString = await response.stream.bytesToString();
    final jsonResp = json.decode(resString);

    if (jsonResp['secure_url'] != null) {
      return jsonResp['secure_url'];
    } else {
      throw Exception(
        'Failed to upload image: ${jsonResp['error'] ?? 'unknown error'}',
      );
    }
  }
}
