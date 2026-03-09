import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/follow_service.dart';
import 'chat_page.dart';
import 'profile_page.dart';

enum FollowTab { followers, following }

const Color kBg = Color(0xFF0B0B12);
const Color kSurface = Color(0xFF121222);
const Color kDivider = Color(0xFF23233A);
const Color kText = Color(0xFFF2F2F7);
const Color kTextSoft = Color(0xFFB7B7C8);
const Color kAccent = Color(0xFFFF4D8D);
const Color kAccent2 = Color(0xFF7C4DFF);

class FollowersFollowingPage extends StatelessWidget {
  final String profileUid;
  final FollowTab initialTab;

  const FollowersFollowingPage({
    super.key,
    required this.profileUid,
    required this.initialTab,
  });

  bool _isHttpUrl(String? url) {
    if (url == null) return false;
    final u = url.trim().toLowerCase();
    return u.startsWith('http://') || u.startsWith('https://');
  }

  String _displayUsername(String raw) {
    final s = raw.trim();
    if (s.startsWith('@')) return s.substring(1);
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser!.uid;

    return DefaultTabController(
      length: 2,
      initialIndex: initialTab == FollowTab.followers ? 0 : 1,
      child: Scaffold(
        backgroundColor: kBg,
        appBar: AppBar(
          backgroundColor: kBg,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          iconTheme: const IconThemeData(color: kText),
          title: const Text(
            "Connections",
            style: TextStyle(color: kText, fontWeight: FontWeight.w800),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(60),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              child: Container(
                height: 40,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: kSurface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: kDivider),
                ),
                child: TabBar(
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelColor: Colors.white,
                  unselectedLabelColor: kTextSoft,
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                  indicator: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: const LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [kAccent2, kAccent],
                    ),
                  ),
                  tabs: const [
                    Tab(text: "Followers"),
                    Tab(text: "Following"),
                  ],
                ),
              ),
            ),
          ),
        ),
        body: TabBarView(
          children: [
            _FollowList(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(profileUid)
                  .collection('followers')
                  .snapshots(),
              myUid: myUid,
              isHttpUrl: _isHttpUrl,
              displayUsername: _displayUsername,
            ),
            _FollowList(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(profileUid)
                  .collection('following')
                  .snapshots(),
              myUid: myUid,
              isHttpUrl: _isHttpUrl,
              displayUsername: _displayUsername,
            ),
          ],
        ),
      ),
    );
  }
}

class _FollowList extends StatelessWidget {
  final Stream<QuerySnapshot> stream;
  final String myUid;
  final bool Function(String?) isHttpUrl;
  final String Function(String) displayUsername;

  const _FollowList({
    required this.stream,
    required this.myUid,
    required this.isHttpUrl,
    required this.displayUsername,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Center(
            child: Text(
              "Sorry, something went wrong",
              style: TextStyle(color: kTextSoft),
            ),
          );
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return const Center(
            child: Text("Nothing here yet", style: TextStyle(color: kTextSoft)),
          );
        }

        final uids = docs.map((d) => d.id).toList();

        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: uids.length,
          separatorBuilder: (_, __) => Container(height: 1, color: kDivider),
          itemBuilder: (context, index) {
            final uid = uids[index];

            return FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .get(),
              builder: (context, userSnap) {
                final data =
                    userSnap.data?.data() as Map<String, dynamic>? ?? {};
                final usernameRaw = (data['username'] ?? 'user').toString();
                final username = displayUsername(usernameRaw);
                final photoUrl = (data['photoUrl'] ?? '').toString();
                final isMe = uid == myUid;

                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ProfilePage(uid: uid),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ProfilePage(uid: uid),
                                ),
                              );
                            },
                            child: CircleAvatar(
                              radius: 22,
                              backgroundColor: const Color(0xFF2A2A3E),
                              backgroundImage: isHttpUrl(photoUrl)
                                  ? NetworkImage(photoUrl)
                                  : null,
                              child: !isHttpUrl(photoUrl)
                                  ? const Icon(
                                      Icons.person,
                                      color: kText,
                                      size: 20,
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 12),

                          // Name area (Expanded -> prevents layout issues)
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  username,
                                  style: const TextStyle(
                                    color: kText,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                // ✅ Removed grey hint text (Tap to view profile)
                              ],
                            ),
                          ),

                          if (!isMe)
                            _TrailingActions(otherUid: uid)
                          else
                            const SizedBox(width: 6),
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
    );
  }
}

class _TrailingActions extends StatelessWidget {
  final String otherUid;

  const _TrailingActions({required this.otherUid});

  @override
  Widget build(BuildContext context) {
    final followService = FollowService();

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;

        final superCompact = w < 95;
        final compact = w < 170;

        return StreamBuilder<bool>(
          stream: followService.isFollowingStream(otherUid),
          builder: (context, snap) {
            final following = snap.data ?? false;

            Future<void> toggle() async {
              if (following) {
                await followService.unfollow(otherUid);
              } else {
                await followService.follow(otherUid);
              }
            }

            Widget followButton() {
              if (superCompact) {
                return IconButton(
                  tooltip: following ? "Unfollow" : "Follow",
                  onPressed: toggle,
                  icon: Icon(
                    following
                        ? Icons.person_remove_alt_1
                        : Icons.person_add_alt_1,
                    color: kText,
                  ),
                );
              }

              return SizedBox(
                height: 34,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    backgroundColor: following
                        ? const Color(0xFF2A2A3E)
                        : kAccent,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: toggle,
                  child: Text(
                    following ? "Following" : "Follow",
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              );
            }

            Widget messageIcon() {
              return SizedBox(
                height: 34,
                width: 44,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: kText,
                    side: const BorderSide(color: kDivider),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatPage(otherUid: otherUid),
                      ),
                    );
                  },
                  child: const Icon(Icons.chat_bubble_outline, size: 18),
                ),
              );
            }

            if (superCompact) return followButton();
            if (compact) return followButton();

            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                followButton(),
                const SizedBox(width: 8),
                messageIcon(),
              ],
            );
          },
        );
      },
    );
  }
}
