import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'inbox_page.dart';
import '../services/like_service.dart';
import 'comments_page.dart';
import 'profile_page.dart';

const Color kBg = Color(0xFF0B0B12);
const Color kSurface = Color(0xFF121222);
const Color kDivider = Color(0xFF23233A);
const Color kText = Color(0xFFF2F2F7);
const Color kTextSoft = Color(0xFFB7B7C8);
const Color kAccent = Color(0xFFFF4D8D);
const Color kAccent2 = Color(0xFF7C4DFF);

class FeedPage extends StatelessWidget {
  const FeedPage({super.key});

  bool _isHttpUrl(String? url) {
    if (url == null) return false;
    final u = url.trim().toLowerCase();
    return u.startsWith('http://') || u.startsWith('https://');
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: kText),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF151526), Color(0x000B0B12)],
            ),
          ),
        ),
        title: const Text(
          "NepoGram",
          style: TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
            color: kText,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.favorite_border, color: kText),
          ),
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const InboxPage()),
              );
            },
            icon: const Icon(Icons.send_outlined, color: kText),
          ),
        ],
      ),

      // ✅ Personalized feed: my posts + following posts
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(currentUid)
            .collection('following')
            .snapshots(),
        builder: (context, followSnap) {
          if (followSnap.hasError) {
            return Center(
              child: Text(
                "Follow error: ${followSnap.error}",
                style: const TextStyle(color: kTextSoft),
              ),
            );
          }
          if (!followSnap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final followingDocs = followSnap.data!.docs;

          // Firestore whereIn max is 10 values
          final ids = <String>[currentUid];
          for (final d in followingDocs) {
            if (ids.length >= 10) break;
            ids.add(d.id);
          }

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('posts')
                .where('uid', whereIn: ids)
                .snapshots(),
            builder: (context, postSnap) {
              if (postSnap.hasError) {
                return Center(
                  child: Text(
                    "Feed error: ${postSnap.error}",
                    style: const TextStyle(color: kTextSoft),
                  ),
                );
              }
              if (!postSnap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final posts = postSnap.data!.docs;

              if (posts.isEmpty) {
                return const Center(
                  child: Text(
                    "No posts yet",
                    style: TextStyle(color: kTextSoft),
                  ),
                );
              }

              // Local sort by createdAt desc (no index needed)
              posts.sort((a, b) {
                final ad = a.data() as Map<String, dynamic>;
                final bd = b.data() as Map<String, dynamic>;
                final at = ad['createdAt'];
                final bt = bd['createdAt'];
                final aMs = (at is Timestamp) ? at.millisecondsSinceEpoch : 0;
                final bMs = (bt is Timestamp) ? bt.millisecondsSinceEpoch : 0;
                return bMs.compareTo(aMs);
              });

              return ListView.builder(
                itemCount: posts.length,
                itemBuilder: (context, index) {
                  final doc = posts[index];
                  final data = doc.data() as Map<String, dynamic>;

                  return PostCard(
                    postId: doc.id,
                    postOwnerUid: (data['uid'] ?? '').toString(),
                    username: (data['username'] ?? '').toString(),
                    caption: (data['caption'] ?? '').toString(),
                    likeCount: (data['likeCount'] ?? 0) as int,
                    imageUrl: (data['imageUrl'] ?? '').toString(),
                    timeText: _timeAgo(data['createdAt']),
                    isHttpUrl: _isHttpUrl,
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  String _timeAgo(dynamic createdAt) {
    try {
      if (createdAt == null) return "now";
      final dt = (createdAt as Timestamp).toDate();
      final diff = DateTime.now().difference(dt);

      if (diff.inSeconds < 60) return "now";
      if (diff.inMinutes < 60) return "${diff.inMinutes}m";
      if (diff.inHours < 24) return "${diff.inHours}h";
      if (diff.inDays < 7) return "${diff.inDays}d";

      final weeks = (diff.inDays / 7).floor();
      if (weeks < 4) return "${weeks}w";

      final months = (diff.inDays / 30).floor();
      if (months < 12) return "${months}mo";

      final years = (diff.inDays / 365).floor();
      return "${years}y";
    } catch (_) {
      return "";
    }
  }
}

class PostHeaderAvatar extends StatelessWidget {
  final String uid;

  const PostHeaderAvatar({super.key, required this.uid});

  bool _isHttpUrl(String? url) {
    if (url == null) return false;
    final u = url.trim().toLowerCase();
    return u.startsWith('http://') || u.startsWith('https://');
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .snapshots(),
      builder: (context, snap) {
        final data = snap.data?.data() as Map<String, dynamic>? ?? {};
        final photoUrl = data['photoUrl']?.toString();

        return CircleAvatar(
          radius: 18,
          backgroundColor: const Color(0xFF2A2A3E),
          backgroundImage: _isHttpUrl(photoUrl)
              ? NetworkImage(photoUrl!)
              : null,
          child: !_isHttpUrl(photoUrl)
              ? const Icon(Icons.person, size: 18, color: kText)
              : null,
        );
      },
    );
  }
}

class PostCard extends StatefulWidget {
  final String postId;
  final String postOwnerUid;
  final String username;
  final String caption;
  final int likeCount;
  final String imageUrl;
  final String timeText;
  final bool Function(String?) isHttpUrl;

  const PostCard({
    super.key,
    required this.postId,
    required this.postOwnerUid,
    required this.username,
    required this.caption,
    required this.likeCount,
    required this.imageUrl,
    required this.timeText,
    required this.isHttpUrl,
  });

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard>
    with SingleTickerProviderStateMixin {
  final LikeService _likeService = LikeService();
  late final AnimationController _heartController;

  @override
  void initState() {
    super.initState();
    _heartController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 520),
    );
  }

  @override
  void dispose() {
    _heartController.dispose();
    super.dispose();
  }

  Future<void> _doubleTapLike(bool currentlyLiked) async {
    // ✅ if not liked, like it first (async)
    if (!currentlyLiked) {
      await _likeService.toggleLike(widget.postId);
      // ✅ FIX: widget could be disposed while waiting above
      if (!mounted) return;
    }

    // ✅ play animation (safe)
    _heartController.forward(from: 0);
    await Future.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    _heartController.reverse();
  }

  @override
  Widget build(BuildContext context) {
    const double side = 12;

    return Column(
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: side, vertical: 10),
          child: Row(
            children: [
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProfilePage(uid: widget.postOwnerUid),
                    ),
                  );
                },
                child: PostHeaderAvatar(uid: widget.postOwnerUid),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProfilePage(uid: widget.postOwnerUid),
                      ),
                    );
                  },
                  child: Text(
                    widget.username,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: kText,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _showPostMenu(context),
                icon: const Icon(Icons.more_vert, color: kText),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),

        // Image + double tap heart
        StreamBuilder<bool>(
          stream: _likeService.isLikedStream(widget.postId),
          builder: (context, likeSnap) {
            final liked = likeSnap.data ?? false;

            return GestureDetector(
              onDoubleTap: () => _doubleTapLike(liked),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: Container(
                      color: kSurface,
                      child: widget.imageUrl.isNotEmpty
                          ? Image.network(
                              widget.imageUrl,
                              fit: BoxFit.cover,
                              loadingBuilder: (context, child, progress) {
                                if (progress == null) return child;
                                return const Center(
                                  child: CircularProgressIndicator(),
                                );
                              },
                              errorBuilder: (_, __, ___) => const Center(
                                child: Text(
                                  "Image failed to load",
                                  style: TextStyle(color: kTextSoft),
                                ),
                              ),
                            )
                          : const Center(
                              child: Text(
                                "Image (coming soon)",
                                style: TextStyle(color: kTextSoft),
                              ),
                            ),
                    ),
                  ),

                  FadeTransition(
                    opacity: TweenSequence<double>([
                      TweenSequenceItem(
                        tween: Tween(
                          begin: 0.0,
                          end: 1.0,
                        ).chain(CurveTween(curve: Curves.easeOut)),
                        weight: 35,
                      ),
                      TweenSequenceItem(
                        tween: Tween(
                          begin: 1.0,
                          end: 0.0,
                        ).chain(CurveTween(curve: Curves.easeIn)),
                        weight: 65,
                      ),
                    ]).animate(_heartController),
                    child: ScaleTransition(
                      scale: TweenSequence<double>([
                        TweenSequenceItem(
                          tween: Tween(
                            begin: 0.75,
                            end: 1.18,
                          ).chain(CurveTween(curve: Curves.easeOutBack)),
                          weight: 70,
                        ),
                        TweenSequenceItem(
                          tween: Tween(
                            begin: 1.18,
                            end: 1.0,
                          ).chain(CurveTween(curve: Curves.easeInOut)),
                          weight: 30,
                        ),
                      ]).animate(_heartController),
                      child: const Icon(
                        Icons.favorite,
                        size: 92,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),

        // Actions
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 4),
          child: Row(
            children: [
              StreamBuilder<bool>(
                stream: _likeService.isLikedStream(widget.postId),
                builder: (context, snap) {
                  final liked = snap.data ?? false;
                  return _ActionIcon(
                    icon: liked ? Icons.favorite : Icons.favorite_border,
                    color: liked ? kAccent : kText,
                    onTap: () => _likeService.toggleLike(widget.postId),
                  );
                },
              ),
              _ActionIcon(
                icon: Icons.chat_bubble_outline,
                color: kText,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CommentsPage(postId: widget.postId),
                    ),
                  );
                },
              ),
              const Spacer(),
              _ActionIcon(
                icon: Icons.bookmark_border,
                color: kText,
                onTap: () {},
              ),
            ],
          ),
        ),

        // Meta
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: side),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                "${widget.likeCount} likes",
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: kText,
                ),
              ),
              const SizedBox(height: 4),
              RichText(
                text: TextSpan(
                  style: DefaultTextStyle.of(
                    context,
                  ).style.copyWith(fontSize: 14, color: kText),
                  children: [
                    TextSpan(
                      text: widget.username,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: kText,
                      ),
                    ),
                    const TextSpan(text: "  "),
                    TextSpan(text: widget.caption),
                  ],
                ),
              ),
              const SizedBox(height: 6),

              // Preview comments (top 2)
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('posts')
                    .doc(widget.postId)
                    .collection('comments')
                    .orderBy('createdAt', descending: true)
                    .limit(2)
                    .snapshots(),
                builder: (context, snap) {
                  final docs = snap.data?.docs ?? [];
                  if (docs.isEmpty) return const SizedBox.shrink();

                  final preview = docs.reversed.toList();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: preview.map((d) {
                      final m = d.data() as Map<String, dynamic>;
                      final u = (m['username'] ?? 'user').toString();
                      final t = (m['text'] ?? '').toString();

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: RichText(
                          text: TextSpan(
                            style: DefaultTextStyle.of(
                              context,
                            ).style.copyWith(fontSize: 13, color: kTextSoft),
                            children: [
                              TextSpan(
                                text: u.startsWith('@') ? u : '@$u',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: kText,
                                ),
                              ),
                              const TextSpan(text: "  "),
                              TextSpan(text: t),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),

              const SizedBox(height: 6),

              // View all comments
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('posts')
                    .doc(widget.postId)
                    .collection('comments')
                    .snapshots(),
                builder: (context, snap) {
                  final count = snap.data?.docs.length ?? 0;
                  return GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CommentsPage(postId: widget.postId),
                        ),
                      );
                    },
                    child: Text(
                      "View all $count comments",
                      style: const TextStyle(color: kTextSoft, fontSize: 13),
                    ),
                  );
                },
              ),

              const SizedBox(height: 6),
              Text(
                widget.timeText,
                style: const TextStyle(color: kTextSoft, fontSize: 11),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),

        Container(height: 1, color: kDivider),
      ],
    );
  }

  void _showPostMenu(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: kSurface,
      builder: (_) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (currentUid == widget.postOwnerUid)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: const Text(
                    "Delete",
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _confirmDelete(context);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.report_gmailerrorred, color: kText),
                title: const Text(
                  "Report (later)",
                  style: TextStyle(color: kText),
                ),
                onTap: () => Navigator.pop(context),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _confirmDelete(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text("Delete post?", style: TextStyle(color: kText)),
        content: const Text(
          "This action cannot be undone.",
          style: TextStyle(color: kTextSoft),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await FirebaseFirestore.instance
                  .collection('posts')
                  .doc(widget.postId)
                  .delete();
            },
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;

  const _ActionIcon({required this.icon, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 40,
      child: IconButton(
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
        onPressed: onTap,
        icon: Icon(icon, color: color ?? kText),
      ),
    );
  }
}
