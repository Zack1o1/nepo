import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/follow_service.dart';
import 'chat_page.dart';
import 'edit_profile_page.dart';
import 'followers_following_page.dart';
import 'post_detail_page.dart';
import 'reels_page.dart';

// --- Dark premium palette ---
const Color kBg = Color(0xFF0B0B12);
const Color kSurface = Color(0xFF121222);
const Color kDivider = Color(0xFF23233A);
const Color kText = Color(0xFFF2F2F7);
const Color kTextSoft = Color(0xFFB7B7C8);
const Color kAccent = Color(0xFFFF4D8D);
const Color kAccent2 = Color(0xFF7C4DFF);

class ProfilePage extends StatelessWidget {
  final String? uid;
  const ProfilePage({super.key, this.uid});

  bool _isHttpUrl(String? url) {
    if (url == null) return false;
    final u = url.trim().toLowerCase();
    return u.startsWith('http://') || u.startsWith('https://');
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser!.uid;
    final profileUid = uid ?? currentUid;
    final isMe = profileUid == currentUid;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: kBg,
        body: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(profileUid)
              .snapshots(),
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(
                child: Text(
                  "Profile error: ${snap.error}",
                  style: const TextStyle(color: kTextSoft),
                ),
              );
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final data = snap.data!.data() as Map<String, dynamic>? ?? {};
            final username = (data['username'] ?? 'user').toString();
            final bio = (data['bio'] ?? '').toString();
            final photoUrl = (data['photoUrl'] ?? '').toString();

            return NestedScrollView(
              headerSliverBuilder: (context, inner) => [
                SliverAppBar(
                  pinned: true,
                  backgroundColor: kBg,
                  elevation: 0,
                  surfaceTintColor: Colors.transparent,
                  iconTheme: const IconThemeData(color: kText),
                  title: Text(
                    username,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: kText,
                      letterSpacing: 0.2,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  actions: [
                    if (isMe)
                      IconButton(
                        tooltip: "Logout",
                        onPressed: _logout,
                        icon: const Icon(Icons.logout, color: kText),
                      ),
                  ],
                ),

                // Profile header
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: kSurface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: kDivider),
                      ),
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _PremiumAvatar(photoUrl: photoUrl),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    _PostsCount(uid: profileUid),
                                    _StatTap(
                                      child: StreamBuilder<int>(
                                        stream: FollowService()
                                            .followersCountStream(profileUid),
                                        builder: (context, s) => _simpleCount(
                                          s.data ?? 0,
                                          "Followers",
                                        ),
                                      ),
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                FollowersFollowingPage(
                                                  profileUid: profileUid,
                                                  initialTab:
                                                      FollowTab.followers,
                                                ),
                                          ),
                                        );
                                      },
                                    ),
                                    _StatTap(
                                      child: StreamBuilder<int>(
                                        stream: FollowService()
                                            .followingCountStream(profileUid),
                                        builder: (context, s) => _simpleCount(
                                          s.data ?? 0,
                                          "Following",
                                        ),
                                      ),
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                FollowersFollowingPage(
                                                  profileUid: profileUid,
                                                  initialTab:
                                                      FollowTab.following,
                                                ),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            username,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                              color: kText,
                            ),
                          ),
                          if (bio.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              bio,
                              style: const TextStyle(
                                color: kTextSoft,
                                fontSize: 13,
                                height: 1.3,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),

                          // Buttons
                          Row(
                            children: [
                              if (isMe) ...[
                                Expanded(
                                  child: _PremiumOutlineButton(
                                    text: "Edit profile",
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => EditProfilePage(
                                            uid: profileUid,
                                            currentUsername: username,
                                            currentBio: bio,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ] else ...[
                                Expanded(
                                  child: StreamBuilder<bool>(
                                    stream: FollowService().isFollowingStream(
                                      profileUid,
                                    ),
                                    builder: (context, s) {
                                      final following = s.data ?? false;

                                      return _GradientButton(
                                        text: following
                                            ? "Following"
                                            : "Follow",
                                        onPressed: () async {
                                          if (following) {
                                            await FollowService().unfollow(
                                              profileUid,
                                            );
                                          } else {
                                            await FollowService().follow(
                                              profileUid,
                                            );
                                          }
                                        },

                                        muted: following,
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _PremiumOutlineButton(
                                    text: "Message",
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              ChatPage(otherUid: profileUid),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                SliverPersistentHeader(
                  pinned: true,
                  delegate: _PinnedTabBarDelegate(
                    background: kBg,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                      decoration: BoxDecoration(
                        color: kBg,
                        border: Border(bottom: BorderSide(color: kDivider)),
                      ),
                      child: _GradientTabBar(),
                    ),
                  ),
                ),
              ],

              // Body tabs
              body: TabBarView(
                children: [
                  _PostsGrid(uid: profileUid, isHttpUrl: _isHttpUrl),
                  _ReelsGrid(uid: profileUid, isHttpUrl: _isHttpUrl),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  static Widget _simpleCount(int count, String label) {
    return Column(
      children: [
        Text(
          "$count",
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 16,
            color: kText,
          ),
        ),
        Text(label, style: const TextStyle(fontSize: 12, color: kTextSoft)),
      ],
    );
  }
}

/* ----------------------------- Tabs UI ----------------------------- */

class _GradientTabBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return TabBar(
      dividerColor: Colors.transparent,
      indicatorSize: TabBarIndicatorSize.tab,
      labelColor: kText,
      unselectedLabelColor: kTextSoft,
      labelStyle: const TextStyle(fontWeight: FontWeight.w900),
      unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
      indicator: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(
          colors: [kAccent, kAccent2],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      tabs: const [
        Tab(text: "Posts"),
        Tab(text: "Reels"),
      ],
    );
  }
}

class _PinnedTabBarDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final Color background;

  _PinnedTabBarDelegate({required this.child, required this.background});

  @override
  double get minExtent => 56;

  @override
  double get maxExtent => 56;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return ColoredBox(color: background, child: child);
  }

  @override
  bool shouldRebuild(covariant _PinnedTabBarDelegate oldDelegate) {
    return oldDelegate.child != child || oldDelegate.background != background;
  }
}

/* --------------------------- Posts Grid --------------------------- */

class _PostsGrid extends StatelessWidget {
  final String uid;
  final bool Function(String?) isHttpUrl;

  const _PostsGrid({required this.uid, required this.isHttpUrl});

  @override
  Widget build(BuildContext context) {
    final stream = FirebaseFirestore.instance
        .collection('posts')
        .where('uid', isEqualTo: uid)
        .snapshots();

    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Text(
              "Grid error: ${snap.error}",
              style: const TextStyle(color: kTextSoft),
            ),
          );
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final posts = snap.data!.docs;
        if (posts.isEmpty) {
          return const Center(
            child: Text("No posts yet", style: TextStyle(color: kTextSoft)),
          );
        }

        return Container(
          color: kDivider,
          padding: const EdgeInsets.all(1.2),
          child: GridView.builder(
            padding: EdgeInsets.zero,
            itemCount: posts.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 1.2,
              mainAxisSpacing: 1.2,
            ),
            itemBuilder: (context, index) {
              final doc = posts[index];
              final p = doc.data() as Map<String, dynamic>;
              final imageUrl = (p['imageUrl'] ?? '').toString();

              return GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PostDetailPage(postId: doc.id),
                  ),
                ),
                child: Container(
                  color: kSurface,
                  child: isHttpUrl(imageUrl)
                      ? Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Center(
                            child: Icon(
                              Icons.broken_image_outlined,
                              color: kTextSoft,
                            ),
                          ),
                        )
                      : const Center(
                          child: Icon(Icons.image_outlined, color: kTextSoft),
                        ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

/* --------------------------- Reels Grid --------------------------- */

class _ReelsGrid extends StatelessWidget {
  final String uid;
  final bool Function(String?) isHttpUrl;

  const _ReelsGrid({required this.uid, required this.isHttpUrl});

  String _cloudinaryVideoToThumb(String url) {
    if (!url.contains("res.cloudinary.com") || !url.contains("/upload/")) {
      return "";
    }
    final withFrame = url.replaceFirst("/upload/", "/upload/so_0/");
    if (withFrame.endsWith(".mp4")) return withFrame.replaceAll(".mp4", ".jpg");
    if (withFrame.endsWith(".mov")) return withFrame.replaceAll(".mov", ".jpg");
    return "";
  }

  @override
  Widget build(BuildContext context) {
    final stream = FirebaseFirestore.instance
        .collection('reels')
        .where('uid', isEqualTo: uid)
        .snapshots();

    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Text(
              "Reels error: ${snap.error}",
              style: const TextStyle(color: kTextSoft),
            ),
          );
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final reels = snap.data!.docs;
        if (reels.isEmpty) {
          return const Center(
            child: Text("No reels yet", style: TextStyle(color: kTextSoft)),
          );
        }

        return Container(
          color: kDivider,
          padding: const EdgeInsets.all(1.2),
          child: GridView.builder(
            padding: EdgeInsets.zero,
            itemCount: reels.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 1.2,
              mainAxisSpacing: 1.2,
            ),
            itemBuilder: (context, index) {
              final doc = reels[index];
              final r = doc.data() as Map<String, dynamic>;
              final videoUrl = (r['videoUrl'] ?? '').toString();
              final thumbUrlFromDb = (r['thumbUrl'] ?? '').toString();
              final fallbackThumb = _cloudinaryVideoToThumb(videoUrl);
              final thumbUrl = isHttpUrl(thumbUrlFromDb)
                  ? thumbUrlFromDb
                  : (isHttpUrl(fallbackThumb) ? fallbackThumb : "");

              return GestureDetector(
                onTap: () {
                  // simplest: open ReelsPage
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ReelsPage()),
                  );
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      color: kSurface,
                      child: thumbUrl.isNotEmpty
                          ? Image.network(
                              thumbUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Center(
                                child: Icon(
                                  Icons.movie_outlined,
                                  color: kTextSoft,
                                ),
                              ),
                            )
                          : const Center(
                              child: Icon(
                                Icons.movie_outlined,
                                color: kTextSoft,
                              ),
                            ),
                    ),
                    // small reel icon overlay
                    const Positioned(
                      right: 6,
                      top: 6,
                      child: Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white70,
                        size: 18,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

/* ----------------------------- Widgets ---------------------------- */

class _PremiumAvatar extends StatelessWidget {
  final String photoUrl;
  const _PremiumAvatar({required this.photoUrl});

  bool _isHttpUrl(String? url) {
    if (url == null) return false;
    final u = url.trim().toLowerCase();
    return u.startsWith('http://') || u.startsWith('https://');
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = _isHttpUrl(photoUrl);

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: const LinearGradient(
          colors: [kAccent, kAccent2],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: CircleAvatar(
        radius: 42,
        backgroundColor: const Color(0xFF1B1B2D),
        backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
        child: !hasPhoto
            ? const Icon(Icons.person, size: 42, color: kTextSoft)
            : null,
      ),
    );
  }
}

class _PostsCount extends StatelessWidget {
  final String uid;
  const _PostsCount({required this.uid});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('posts')
          .where('uid', isEqualTo: uid)
          .snapshots(),
      builder: (context, snap) {
        final count = snap.data?.docs.length ?? 0;
        return Column(
          children: [
            Text(
              "$count",
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 16,
                color: kText,
              ),
            ),
            const Text(
              "Posts",
              style: TextStyle(fontSize: 12, color: kTextSoft),
            ),
          ],
        );
      },
    );
  }
}

class _StatTap extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  const _StatTap({required this.child, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: child,
      ),
    );
  }
}

class _PremiumOutlineButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;

  const _PremiumOutlineButton({required this.text, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: kText,
        side: const BorderSide(color: kDivider),
        backgroundColor: const Color(0xFF0F0F1C),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(vertical: 12),
      ),
      onPressed: onPressed,
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.w900)),
    );
  }
}

class _GradientButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;
  final bool muted;

  const _GradientButton({
    required this.text,
    required this.onPressed,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    final gradient = muted
        ? const LinearGradient(colors: [Color(0xFF2A2A3E), Color(0xFF2A2A3E)])
        : const LinearGradient(
            colors: [kAccent, kAccent2],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          );

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onPressed,
      child: Ink(
        height: 48,
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            text,
            style: const TextStyle(color: kText, fontWeight: FontWeight.w900),
          ),
        ),
      ),
    );
  }
}
