import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class CommentsPage extends StatelessWidget {
  final String reportId;
  final String reportTitle;

  const CommentsPage({
    super.key,
    required this.reportId,
    required this.reportTitle,
  });

  @override
  Widget build(BuildContext context) {
    final commentController = TextEditingController();
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: Text("Comments: $reportTitle"),
        backgroundColor: Colors.redAccent,
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('crime_reports')
                  .doc(reportId)
                  .collection('comments')
                  .orderBy('timestamp', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text("Error loading comments"));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data!.docs;
                if (docs.isEmpty) {
                  return const Center(
                    child: Text(
                      "💬 No comments yet. Be the first!",
                      textAlign: TextAlign.center,
                    ),
                  );
                }

                return ListView.builder(
                  reverse: true,
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final data = doc.data() as Map<String, dynamic>;
                    final text = data['text'] ?? '';
                    final email = data['userEmail'] ?? '';
                    final timestamp = (data['timestamp'] as Timestamp?)
                        ?.toDate();

                    // New vote logic
                    final votes = Map<String, int>.from(data['votes'] ?? {});
                    final upvotes = (data['upvotes'] ?? 0) as int;
                    final downvotes = (data['downvotes'] ?? 0) as int;
                    final currentUserVote = votes[user?.uid] ?? 0;

                    final commentOwnerId = data['userId'];

                    return FutureBuilder<DocumentSnapshot>(
                      future: FirebaseFirestore.instance
                          .collection('users')
                          .doc(commentOwnerId)
                          .get(),
                      builder: (context, userSnapshot) {
                        String displayName = email;
                        String avatarUrl = '';
                        if (userSnapshot.hasData && userSnapshot.data!.exists) {
                          final userData =
                              userSnapshot.data!.data() as Map<String, dynamic>;
                          displayName = userData['name'] ?? email;
                          avatarUrl = userData['profileImage'] ?? '';
                        }

                        return ListTile(
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundImage: avatarUrl.isNotEmpty
                                ? NetworkImage(avatarUrl)
                                : null,
                            child: avatarUrl.isEmpty
                                ? const Icon(Icons.person, size: 16)
                                : null,
                          ),
                          title: Text(
                            displayName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(text),
                              const SizedBox(height: 4),
                              Text(
                                "${timestamp != null ? timestamp.toLocal().toString() : ''}",
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    icon: Icon(
                                      Icons.thumb_up_alt_outlined,
                                      color: currentUserVote == 1
                                          ? Colors.green
                                          : null,
                                    ),
                                    onPressed: user == null
                                        ? null
                                        : () => _voteComment(
                                            reportId,
                                            doc.id,
                                            true,
                                            votes,
                                            upvotes,
                                            downvotes,
                                          ),
                                  ),
                                  Text(upvotes.toString()),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: Icon(
                                      Icons.thumb_down_alt_outlined,
                                      color: currentUserVote == -1
                                          ? Colors.red
                                          : null,
                                    ),
                                    onPressed: user == null
                                        ? null
                                        : () => _voteComment(
                                            reportId,
                                            doc.id,
                                            false,
                                            votes,
                                            upvotes,
                                            downvotes,
                                          ),
                                  ),
                                  Text(downvotes.toString()),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
          if (user != null)
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: commentController,
                      decoration: const InputDecoration(
                        hintText: "Write a comment...",
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                    ),
                    onPressed: () async {
                      final text = commentController.text.trim();
                      if (text.isEmpty) return;

                      try {
                        await FirebaseFirestore.instance
                            .collection('crime_reports')
                            .doc(reportId)
                            .collection('comments')
                            .add({
                              'text': text,
                              'userId': user.uid,
                              'userEmail': user.email ?? '',
                              'timestamp': FieldValue.serverTimestamp(),
                              'votes': {}, // NEW: store map not int
                              'upvotes': 0,
                              'downvotes': 0,
                            });
                        commentController.clear();
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Failed to post comment: $e')),
                        );
                      }
                    },
                    child: const Text("Send"),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _voteComment(
    String reportId,
    String commentId,
    bool isUpvote,
    Map<String, int> votes,
    int upvotes,
    int downvotes,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final docRef = FirebaseFirestore.instance
        .collection('crime_reports')
        .doc(reportId)
        .collection('comments')
        .doc(commentId);

    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) return;

      final data = snapshot.data()!;
      final currentVotes = Map<String, int>.from(data['votes'] ?? {});
      int currentUpvotes = (data['upvotes'] ?? 0) as int;
      int currentDownvotes = (data['downvotes'] ?? 0) as int;

      final uid = user.uid;
      final existingVote = currentVotes[uid];

      if (existingVote == (isUpvote ? 1 : -1)) {
        return; // user already voted same way
      }

      if (existingVote != null) {
        if (existingVote == 1) currentUpvotes -= 1;
        if (existingVote == -1) currentDownvotes -= 1;
      }

      if (isUpvote) {
        currentUpvotes += 1;
        currentVotes[uid] = 1;
      } else {
        currentDownvotes += 1;
        currentVotes[uid] = -1;
      }

      transaction.update(docRef, {
        'upvotes': currentUpvotes,
        'downvotes': currentDownvotes,
        'votes': currentVotes,
      });
    });
  }
}
