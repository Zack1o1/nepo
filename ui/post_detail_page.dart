import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'feed_page.dart';

class PostDetailPage extends StatelessWidget {
  final String postId;

  const PostDetailPage({super.key, required this.postId});

  bool _isHttpUrl(String? url) {
    if (url == null) return false;
    final u = url.trim().toLowerCase();
    return u.startsWith('http://') || u.startsWith('https://');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('posts')
            .doc(postId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text("Post error: ${snapshot.error}"));
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.data!.exists) {
            return const Center(child: Text("Post not found"));
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;

          return PostCard(
            postId: postId,
            postOwnerUid: (data['uid'] ?? '').toString(),
            username: (data['username'] ?? 'user').toString(),
            caption: (data['caption'] ?? '').toString(),
            likeCount: (data['likeCount'] ?? 0) as int,
            imageUrl: (data['imageUrl'] ?? '').toString(),
            timeText: "", // optional
            isHttpUrl: _isHttpUrl,
          );
        },
      ),
    );
  }
}
