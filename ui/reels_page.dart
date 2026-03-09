import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'profile_page.dart';

// --- Dark premium palette (same vibe as your app) ---
const Color kBg = Color(0xFF0B0B12);
const Color kSurface = Color(0xFF121222);
const Color kDivider = Color(0xFF23233A);
const Color kText = Color(0xFFF2F2F7);
const Color kTextSoft = Color(0xFFB7B7C8);
const Color kAccent = Color(0xFFFF4D8D);
const Color kAccent2 = Color(0xFF7C4DFF);

class ReelsPage extends StatefulWidget {
  const ReelsPage({super.key});

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> with TickerProviderStateMixin {
  final _pageController = PageController();

  final Map<String, VideoPlayerController> _videoControllers = {};

  final Map<String, AnimationController> _heartControllers = {};

  bool _muted = false;

  String get myUid => FirebaseAuth.instance.currentUser!.uid;

  bool _isHttpUrl(String? url) {
    if (url == null) return false;
    final u = url.trim().toLowerCase();
    return u.startsWith('http://') || u.startsWith('https://');
  }

  @override
  void dispose() {
    for (final c in _videoControllers.values) {
      c.dispose();
    }
    for (final a in _heartControllers.values) {
      a.dispose();
    }
    _pageController.dispose();
    super.dispose();
  }

  AnimationController _heartAnim(String reelId) {
    if (_heartControllers.containsKey(reelId))
      return _heartControllers[reelId]!;
    final c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
      reverseDuration: const Duration(milliseconds: 650),
    );
    _heartControllers[reelId] = c;
    return c;
  }

  Future<VideoPlayerController> _initVideo(String reelId, String url) async {
    if (_videoControllers.containsKey(reelId))
      return _videoControllers[reelId]!;
    final c = VideoPlayerController.networkUrl(Uri.parse(url));
    _videoControllers[reelId] = c;

    await c.initialize();
    c.setLooping(true);
    c.setVolume(_muted ? 0 : 1);

    return c;
  }

  Future<void> _preloadIfPossible({
    required List<QueryDocumentSnapshot> reels,
    required int index,
  }) async {
    Future<void> safePreload(int i) async {
      if (i < 0 || i >= reels.length) return;
      final doc = reels[i];
      final data = doc.data() as Map<String, dynamic>;
      final url = (data['videoUrl'] ?? '').toString();
      if (!_isHttpUrl(url)) return;
      try {
        await _initVideo(doc.id, url);
      } catch (_) {}
    }

    await safePreload(index + 1);
    await safePreload(index - 1);
  }

  void _pauseAllExcept(String keepReelId) {
    for (final e in _videoControllers.entries) {
      if (e.key != keepReelId && e.value.value.isPlaying) {
        e.value.pause();
      }
    }
  }

  void _applyVolumeToAll() {
    for (final c in _videoControllers.values) {
      c.setVolume(_muted ? 0 : 1);
    }
  }

  Future<bool> _isLiked(String reelId) async {
    final ref = FirebaseFirestore.instance
        .collection('reels')
        .doc(reelId)
        .collection('likes')
        .doc(myUid);
    final snap = await ref.get();
    return snap.exists;
  }

  Future<void> _toggleLike(String reelId) async {
    final ref = FirebaseFirestore.instance
        .collection('reels')
        .doc(reelId)
        .collection('likes')
        .doc(myUid);

    final snap = await ref.get();
    if (snap.exists) {
      await ref.delete();
    } else {
      await ref.set({'uid': myUid, 'createdAt': FieldValue.serverTimestamp()});
    }
  }

  Future<void> _doubleTapLike(String reelId) async {
    final liked = await _isLiked(reelId);
    if (!liked) await _toggleLike(reelId);

    final anim = _heartAnim(reelId);
    anim.forward(from: 0);
    await Future.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    anim.reverse();
  }

  void _openProfile(BuildContext context, String uid) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProfilePage(uid: uid)),
    );
  }

  void _openCommentsSheet(
    BuildContext context,
    String reelId,
    String reelOwnerUid,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _ReelCommentsSheet(reelId: reelId, reelOwnerUid: reelOwnerUid),
    );
  }

  Future<void> _confirmDeleteReel({
    required BuildContext context,
    required String reelId,
  }) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: kSurface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 6),
            const Text(
              "Reel options",
              style: TextStyle(
                color: kText,
                fontWeight: FontWeight.w900,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 10),
            ListTile(
              leading: const Icon(
                Icons.delete_outline,
                color: Colors.redAccent,
              ),
              title: const Text(
                "Delete reel",
                style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w800,
                ),
              ),
              subtitle: const Text(
                "Only you can delete this reel",
                style: TextStyle(color: kTextSoft),
              ),
              onTap: () => Navigator.pop(context, true),
            ),
            const Divider(height: 1, color: kDivider),
            ListTile(
              leading: const Icon(Icons.close, color: kText),
              title: const Text(
                "Cancel",
                style: TextStyle(color: kText, fontWeight: FontWeight.w700),
              ),
              onTap: () => Navigator.pop(context, false),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );

    if (ok != true) return;

    await FirebaseFirestore.instance.collection('reels').doc(reelId).delete();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          "Reel deleted",
          style: TextStyle(color: kText, fontWeight: FontWeight.w700),
        ),
        backgroundColor: const Color(0xFF141426),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reelsStream = FirebaseFirestore.instance
        .collection('reels')
        .orderBy('createdAt', descending: true)
        .snapshots();

    return Scaffold(
      backgroundColor: Colors.black,
      body: StreamBuilder<QuerySnapshot>(
        stream: reelsStream,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(
              child: Text(
                "Sorry, something went wrong",
                style: TextStyle(color: Colors.white),
              ),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final reels = snap.data!.docs.cast<QueryDocumentSnapshot>();
          if (reels.isEmpty) {
            return const Center(
              child: Text(
                "No reels yet",
                style: TextStyle(color: Colors.white),
              ),
            );
          }

          return PageView.builder(
            controller: _pageController,
            scrollDirection: Axis.vertical,
            itemCount: reels.length,
            onPageChanged: (index) async {
              final currentReelId = reels[index].id;
              _pauseAllExcept(currentReelId);

              final data = reels[index].data() as Map<String, dynamic>;
              final url = (data['videoUrl'] ?? '').toString();
              if (_isHttpUrl(url)) {
                try {
                  final c = await _initVideo(currentReelId, url);
                  unawaited(
                    Future.delayed(const Duration(milliseconds: 60), () {
                      if (!mounted) return;
                      if (!c.value.isPlaying) c.play();
                    }),
                  );
                } catch (_) {}
              }

              await _preloadIfPossible(reels: reels, index: index);
            },
            itemBuilder: (context, index) {
              final doc = reels[index];
              final reelId = doc.id;

              final data = doc.data() as Map<String, dynamic>;
              final videoUrl = (data['videoUrl'] ?? '').toString();
              final caption = (data['caption'] ?? '').toString();

              final ownerUid = (data['uid'] ?? '').toString();
              final username = (data['username'] ?? 'user').toString();
              final userPhotoUrl = (data['userPhotoUrl'] ?? '').toString();

              final isOwner = ownerUid.isNotEmpty && ownerUid == myUid;

              if (!_isHttpUrl(videoUrl)) {
                return const Center(
                  child: Text(
                    "Invalid reel url",
                    style: TextStyle(color: Colors.white),
                  ),
                );
              }

              return FutureBuilder<VideoPlayerController>(
                future: _initVideo(reelId, videoUrl),
                builder: (context, vcSnap) {
                  if (!vcSnap.hasData)
                    return const Center(child: CircularProgressIndicator());

                  final controller = vcSnap.data!;
                  final heart = _heartAnim(reelId);

                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted) return;
                    if (!_pageController.hasClients) return;
                    final current = _pageController.page?.round() ?? 0;
                    if (current == index) {
                      _pauseAllExcept(reelId);
                      if (!controller.value.isPlaying) {
                        unawaited(
                          Future.delayed(const Duration(milliseconds: 60), () {
                            if (!mounted) return;
                            if (!controller.value.isPlaying) controller.play();
                          }),
                        );
                      }
                      unawaited(_preloadIfPossible(reels: reels, index: index));
                    }
                  });

                  return GestureDetector(
                    onDoubleTap: () => _doubleTapLike(reelId),
                    onTap: () {
                      if (controller.value.isPlaying) {
                        controller.pause();
                      } else {
                        controller.play();
                      }
                    },
                    onLongPress: isOwner
                        ? () => _confirmDeleteReel(
                            context: context,
                            reelId: reelId,
                          )
                        : null,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Video
                        FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: controller.value.size.width,
                            height: controller.value.size.height,
                            child: VideoPlayer(controller),
                          ),
                        ),

                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: SafeArea(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                10,
                                14,
                                10,
                              ),
                              child: Row(
                                children: [
                                  const Text(
                                    "Reels",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    onPressed: () {
                                      setState(() => _muted = !_muted);
                                      _applyVolumeToAll();
                                    },
                                    icon: Icon(
                                      _muted
                                          ? Icons.volume_off_rounded
                                          : Icons.volume_up_rounded,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Heart overlay
                        Center(
                          child: FadeTransition(
                            opacity: TweenSequence<double>([
                              TweenSequenceItem(
                                tween: Tween(
                                  begin: 0.0,
                                  end: 1.0,
                                ).chain(CurveTween(curve: Curves.easeOut)),
                                weight: 30,
                              ),
                              TweenSequenceItem(
                                tween: Tween(
                                  begin: 1.0,
                                  end: 0.0,
                                ).chain(CurveTween(curve: Curves.easeIn)),
                                weight: 70,
                              ),
                            ]).animate(heart),
                            child: ScaleTransition(
                              scale: TweenSequence<double>([
                                TweenSequenceItem(
                                  tween: Tween(
                                    begin: 0.7,
                                    end: 1.2,
                                  ).chain(CurveTween(curve: Curves.easeOut)),
                                  weight: 60,
                                ),
                                TweenSequenceItem(
                                  tween: Tween(
                                    begin: 1.2,
                                    end: 1.0,
                                  ).chain(CurveTween(curve: Curves.easeInOut)),
                                  weight: 40,
                                ),
                              ]).animate(heart),
                              child: const Icon(
                                Icons.favorite,
                                size: 96,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),

                        Positioned(
                          right: 12,
                          bottom: 160,
                          child: Column(
                            children: [
                              // Like + count
                              StreamBuilder<DocumentSnapshot>(
                                stream: FirebaseFirestore.instance
                                    .collection('reels')
                                    .doc(reelId)
                                    .collection('likes')
                                    .doc(myUid)
                                    .snapshots(),
                                builder: (context, likeSnap) {
                                  final liked = likeSnap.data?.exists ?? false;

                                  return GestureDetector(
                                    onTap: () => _toggleLike(reelId),
                                    child: Column(
                                      children: [
                                        Icon(
                                          liked
                                              ? Icons.favorite
                                              : Icons.favorite_border,
                                          color: liked
                                              ? Colors.red
                                              : Colors.white,
                                          size: 34,
                                        ),
                                        const SizedBox(height: 4),
                                        StreamBuilder<QuerySnapshot>(
                                          stream: FirebaseFirestore.instance
                                              .collection('reels')
                                              .doc(reelId)
                                              .collection('likes')
                                              .snapshots(),
                                          builder: (context, countSnap) {
                                            final count =
                                                countSnap.data?.docs.length ??
                                                0;
                                            return Text(
                                              "$count",
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),

                              const SizedBox(height: 18),

                              // Comment + count
                              StreamBuilder<QuerySnapshot>(
                                stream: FirebaseFirestore.instance
                                    .collection('reels')
                                    .doc(reelId)
                                    .collection('comments')
                                    .snapshots(),
                                builder: (context, cSnap) {
                                  final count = cSnap.data?.docs.length ?? 0;

                                  return GestureDetector(
                                    onTap: () => _openCommentsSheet(
                                      context,
                                      reelId,
                                      ownerUid,
                                    ),
                                    child: Column(
                                      children: [
                                        const Icon(
                                          Icons.chat_bubble_outline,
                                          color: Colors.white,
                                          size: 30,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          "$count",
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),

                        Positioned(
                          left: 12,
                          right: 90,
                          bottom: 30,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GestureDetector(
                                onTap: ownerUid.isEmpty
                                    ? null
                                    : () => _openProfile(context, ownerUid),
                                child: Row(
                                  children: [
                                    _ReelOwnerAvatar(
                                      ownerUid: ownerUid,
                                      fallbackPhotoUrl: userPhotoUrl,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        username.startsWith('@')
                                            ? username
                                            : '@$username',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                caption,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (isOwner) ...[
                                const SizedBox(height: 8),
                                const Text(
                                  "Long press to delete",
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        // Play overlay
                        ValueListenableBuilder<VideoPlayerValue>(
                          valueListenable: controller,
                          builder: (context, value, _) {
                            if (value.isPlaying) return const SizedBox.shrink();
                            return const Center(
                              child: Icon(
                                Icons.play_arrow_rounded,
                                size: 86,
                                color: Colors.white70,
                              ),
                            );
                          },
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
    );
  }
}

class _ReelOwnerAvatar extends StatelessWidget {
  final String ownerUid;
  final String fallbackPhotoUrl;

  const _ReelOwnerAvatar({
    required this.ownerUid,
    required this.fallbackPhotoUrl,
  });

  bool _isHttpUrl(String? url) {
    if (url == null) return false;
    final u = url.trim().toLowerCase();
    return u.startsWith('http://') || u.startsWith('https://');
  }

  @override
  Widget build(BuildContext context) {
    if (_isHttpUrl(fallbackPhotoUrl)) {
      return CircleAvatar(
        radius: 16,
        backgroundColor: Colors.grey.shade300,
        backgroundImage: NetworkImage(fallbackPhotoUrl),
      );
    }

    if (ownerUid.isEmpty) {
      return CircleAvatar(
        radius: 16,
        backgroundColor: Colors.grey.shade300,
        child: const Icon(Icons.person, size: 16),
      );
    }

    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance
          .collection('users')
          .doc(ownerUid)
          .get(),
      builder: (context, snap) {
        final data = snap.data?.data() as Map<String, dynamic>? ?? {};
        final url = (data['photoUrl'] ?? '').toString();

        return CircleAvatar(
          radius: 16,
          backgroundColor: Colors.grey.shade300,
          backgroundImage: _isHttpUrl(url) ? NetworkImage(url) : null,
          child: !_isHttpUrl(url) ? const Icon(Icons.person, size: 16) : null,
        );
      },
    );
  }
}

class _ReelCommentsSheet extends StatefulWidget {
  final String reelId;
  final String reelOwnerUid;

  const _ReelCommentsSheet({required this.reelId, required this.reelOwnerUid});

  @override
  State<_ReelCommentsSheet> createState() => _ReelCommentsSheetState();
}

class _ReelCommentsSheetState extends State<_ReelCommentsSheet> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  bool _sending = false;
  String? _error;

  String? _replyToCommentId;
  String? _replyToUsername;

  final Map<String, bool> _showReplies = {};
  bool _inputFocused = false;

  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!mounted) return;
      setState(() => _inputFocused = _focus.hasFocus);
    });
  }

  String _cleanUsername(String username) {
    final u = username.trim();
    return u.startsWith('@') ? u.substring(1) : u;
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

  void _openProfile(String uid) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProfilePage(uid: uid)),
    );
  }

  Future<Map<String, dynamic>> _getMyUser() async {
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(_uid)
        .get();
    return doc.data() ?? {};
  }

  Future<Map<String, dynamic>> _getUserByUid(String uid) async {
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .get();
    return doc.data() ?? {};
  }

  void _setReply(String commentId, String username) {
    setState(() {
      _replyToCommentId = commentId;
      _replyToUsername = _cleanUsername(username);
    });
    FocusScope.of(context).requestFocus(_focus);
  }

  void _clearReply() {
    setState(() {
      _replyToCommentId = null;
      _replyToUsername = null;
    });
  }

  void _showPremiumSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: kText, fontWeight: FontWeight.w700),
        ),
        backgroundColor: const Color(0xFF141426),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      final me = await _getMyUser();
      final username = _cleanUsername((me['username'] ?? 'user').toString());
      final now = FieldValue.serverTimestamp();

      final base = FirebaseFirestore.instance
          .collection('reels')
          .doc(widget.reelId);

      if (_replyToCommentId == null) {
        await base.collection('comments').add({
          'uid': _uid,
          'username': username,
          'text': text,
          'createdAt': now,
        });
      } else {
        await base
            .collection('comments')
            .doc(_replyToCommentId)
            .collection('replies')
            .add({
              'uid': _uid,
              'username': username,
              'text': text,
              'createdAt': now,
            });
        _showReplies[_replyToCommentId!] = true;
      }

      _controller.clear();
      _clearReply();
      if (!mounted) return;
      _showPremiumSnack("Posted");
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = "Failed: $e");
    } finally {
      if (!mounted) return;
      setState(() => _sending = false);
    }
  }

  Future<void> _deleteCommentOrReply({
    required bool isReply,
    required String commentId,
    required String docId,
  }) async {
    final base = FirebaseFirestore.instance
        .collection('reels')
        .doc(widget.reelId)
        .collection('comments')
        .doc(commentId);

    showModalBottomSheet(
      context: context,
      backgroundColor: kSurface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.delete_outline,
                color: Colors.redAccent,
              ),
              title: const Text(
                "Delete",
                style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w900,
                ),
              ),
              onTap: () async {
                Navigator.pop(context);
                if (isReply) {
                  await base.collection('replies').doc(docId).delete();
                } else {
                  await base.delete();
                }
                if (!mounted) return;
                _showPremiumSnack("Deleted");
              },
            ),
            const Divider(height: 1, color: kDivider),
            ListTile(
              leading: const Icon(Icons.close, color: kText),
              title: const Text(
                "Cancel",
                style: TextStyle(color: kText, fontWeight: FontWeight.w700),
              ),
              onTap: () => Navigator.pop(context),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final commentsStream = FirebaseFirestore.instance
        .collection('reels')
        .doc(widget.reelId)
        .collection('comments')
        .orderBy('createdAt', descending: false)
        .snapshots();

    return SafeArea(
      child: Container(
        height: MediaQuery.of(context).size.height * 0.80,
        decoration: const BoxDecoration(
          color: kBg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 6),
            Container(
              width: 46,
              height: 4,
              decoration: BoxDecoration(
                color: kDivider,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              "Comments",
              style: TextStyle(
                color: kText,
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            const Divider(height: 1, color: kDivider),

            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: commentsStream,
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

                  final commentDocs = snap.data!.docs;
                  if (commentDocs.isEmpty) {
                    return const Center(
                      child: Text(
                        "No comments yet",
                        style: TextStyle(color: kTextSoft),
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.only(bottom: 10),
                    itemCount: commentDocs.length,
                    itemBuilder: (context, index) {
                      final commentDoc = commentDocs[index];
                      final data = commentDoc.data() as Map<String, dynamic>;

                      final commentId = commentDoc.id;
                      final commentUid = (data['uid'] ?? '').toString();
                      final username = _cleanUsername(
                        (data['username'] ?? 'user').toString(),
                      );
                      final text = (data['text'] ?? '').toString();
                      final time = _timeAgo(data['createdAt']);

                      final canDelete =
                          commentUid.isNotEmpty &&
                          (commentUid == _uid || widget.reelOwnerUid == _uid);

                      final show = _showReplies[commentId] ?? false;

                      return Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FutureBuilder<Map<String, dynamic>>(
                                  future: commentUid.isEmpty
                                      ? Future.value({})
                                      : _getUserByUid(commentUid),
                                  builder: (context, uSnap) {
                                    final u = uSnap.data ?? {};
                                    final photoUrl = (u['photoUrl'] ?? '')
                                        .toString();
                                    return GestureDetector(
                                      onTap: commentUid.isEmpty
                                          ? null
                                          : () => _openProfile(commentUid),
                                      child: _GradientAvatar(
                                        photoUrl: photoUrl,
                                        radius: 18,
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: GestureDetector(
                                    onLongPress: canDelete
                                        ? () => _deleteCommentOrReply(
                                            isReply: false,
                                            commentId: commentId,
                                            docId: commentId,
                                          )
                                        : null,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Wrap(
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            GestureDetector(
                                              onTap: commentUid.isEmpty
                                                  ? null
                                                  : () => _openProfile(
                                                      commentUid,
                                                    ),
                                              child: Text(
                                                username,
                                                style: const TextStyle(
                                                  color: kText,
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              time,
                                              style: const TextStyle(
                                                color: kTextSoft,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          text,
                                          style: const TextStyle(
                                            color: kText,
                                            fontSize: 14,
                                            height: 1.25,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        GestureDetector(
                                          onTap: () =>
                                              _setReply(commentId, username),
                                          child: const Text(
                                            "Reply",
                                            style: TextStyle(
                                              color: kTextSoft,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Replies section
                          Padding(
                            padding: const EdgeInsets.only(left: 52),
                            child: StreamBuilder<QuerySnapshot>(
                              stream: FirebaseFirestore.instance
                                  .collection('reels')
                                  .doc(widget.reelId)
                                  .collection('comments')
                                  .doc(commentId)
                                  .collection('replies')
                                  .orderBy('createdAt', descending: false)
                                  .snapshots(),
                              builder: (context, replySnap) {
                                final replies = replySnap.data?.docs ?? [];
                                if (replies.isEmpty)
                                  return const SizedBox.shrink();

                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 4),
                                    GestureDetector(
                                      onTap: () => setState(() {
                                        _showReplies[commentId] = !show;
                                      }),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 24,
                                            height: 1,
                                            color: kDivider,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            show
                                                ? "Hide replies"
                                                : "View replies (${replies.length})",
                                            style: const TextStyle(
                                              color: kTextSoft,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (show) ...[
                                      const SizedBox(height: 10),
                                      ...replies.map((r) {
                                        final rd =
                                            r.data() as Map<String, dynamic>;
                                        final rUid = (rd['uid'] ?? '')
                                            .toString();
                                        final rUser = _cleanUsername(
                                          (rd['username'] ?? 'user').toString(),
                                        );
                                        final rText = (rd['text'] ?? '')
                                            .toString();
                                        final rTime = _timeAgo(rd['createdAt']);

                                        final canDeleteReply =
                                            rUid.isNotEmpty &&
                                            (rUid == _uid ||
                                                widget.reelOwnerUid == _uid);

                                        return Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            0,
                                            0,
                                            12,
                                            12,
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              FutureBuilder<
                                                Map<String, dynamic>
                                              >(
                                                future: rUid.isEmpty
                                                    ? Future.value({})
                                                    : _getUserByUid(rUid),
                                                builder: (context, uSnap) {
                                                  final u = uSnap.data ?? {};
                                                  final photoUrl =
                                                      (u['photoUrl'] ?? '')
                                                          .toString();
                                                  return GestureDetector(
                                                    onTap: rUid.isEmpty
                                                        ? null
                                                        : () => _openProfile(
                                                            rUid,
                                                          ),
                                                    child: _GradientAvatar(
                                                      photoUrl: photoUrl,
                                                      radius: 14,
                                                    ),
                                                  );
                                                },
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: GestureDetector(
                                                  onLongPress: canDeleteReply
                                                      ? () =>
                                                            _deleteCommentOrReply(
                                                              isReply: true,
                                                              commentId:
                                                                  commentId,
                                                              docId: r.id,
                                                            )
                                                      : null,
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Wrap(
                                                        crossAxisAlignment:
                                                            WrapCrossAlignment
                                                                .center,
                                                        children: [
                                                          GestureDetector(
                                                            onTap: rUid.isEmpty
                                                                ? null
                                                                : () =>
                                                                      _openProfile(
                                                                        rUid,
                                                                      ),
                                                            child: Text(
                                                              rUser,
                                                              style: const TextStyle(
                                                                color: kText,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w900,
                                                                fontSize: 12,
                                                              ),
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            width: 8,
                                                          ),
                                                          Text(
                                                            rTime,
                                                            style:
                                                                const TextStyle(
                                                                  color:
                                                                      kTextSoft,
                                                                  fontSize: 10,
                                                                ),
                                                          ),
                                                        ],
                                                      ),
                                                      const SizedBox(height: 5),
                                                      Text(
                                                        rText,
                                                        style: const TextStyle(
                                                          color: kText,
                                                          fontSize: 13,
                                                          height: 1.25,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 7),
                                                      GestureDetector(
                                                        onTap: () => _setReply(
                                                          commentId,
                                                          rUser,
                                                        ),
                                                        child: const Text(
                                                          "Reply",
                                                          style: TextStyle(
                                                            color: kTextSoft,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            fontSize: 11,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }),
                                    ],
                                  ],
                                );
                              },
                            ),
                          ),

                          Container(height: 1, color: kDivider),
                        ],
                      );
                    },
                  );
                },
              ),
            ),

            // Reply banner
            if (_replyToCommentId != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                decoration: const BoxDecoration(
                  color: Color(0xFF0F0F1C),
                  border: Border(top: BorderSide(color: kDivider)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        "Replying to $_replyToUsername",
                        style: const TextStyle(
                          color: kText,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      onPressed: _clearReply,
                      icon: const Icon(Icons.close, color: kTextSoft, size: 18),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),

            // Input bar
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: const BoxDecoration(
                  color: kBg,
                  border: Border(top: BorderSide(color: kDivider)),
                ),
                child: Row(
                  children: [
                    FutureBuilder<Map<String, dynamic>>(
                      future: _getUserByUid(_uid),
                      builder: (context, snap) {
                        final u = snap.data ?? {};
                        final photoUrl = (u['photoUrl'] ?? '').toString();
                        return _GradientAvatar(photoUrl: photoUrl, radius: 16);
                      },
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _GradientInputShell(
                        focused: _inputFocused,
                        child: TextField(
                          focusNode: _focus,
                          controller: _controller,
                          minLines: 1,
                          maxLines: 4,
                          style: const TextStyle(color: kText, fontSize: 14),
                          cursorColor: kAccent,
                          decoration: InputDecoration(
                            hintText: _replyToCommentId == null
                                ? "Add a comment..."
                                : "Write a reply...",
                            hintStyle: const TextStyle(color: kTextSoft),
                            border: InputBorder.none,
                            isCollapsed: true,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                          ),
                          onSubmitted: (_) => _sending ? null : _send(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    _GradientSendButton(
                      loading: _sending,
                      onTap: _sending ? null : _send,
                    ),
                  ],
                ),
              ),
            ),

            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8, left: 12, right: 12),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// -------- UI pieces --------

class _GradientAvatar extends StatelessWidget {
  final String photoUrl;
  final double radius;

  const _GradientAvatar({required this.photoUrl, required this.radius});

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
        radius: radius,
        backgroundColor: const Color(0xFF1B1B2D),
        backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
        child: !hasPhoto
            ? Icon(Icons.person, size: radius, color: kTextSoft)
            : null,
      ),
    );
  }
}

class _GradientInputShell extends StatelessWidget {
  final bool focused;
  final Widget child;

  const _GradientInputShell({required this.focused, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        gradient: focused
            ? const LinearGradient(
                colors: [kAccent, kAccent2],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        border: focused ? null : Border.all(color: kDivider),
      ),
      padding: const EdgeInsets.all(1.6),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0F0F1C),
          borderRadius: BorderRadius.circular(999),
        ),
        child: child,
      ),
    );
  }
}

class _GradientSendButton extends StatelessWidget {
  final bool loading;
  final VoidCallback? onTap;

  const _GradientSendButton({required this.loading, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.55 : 1,
        child: Container(
          height: 42,
          width: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              colors: [kAccent, kAccent2],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 10,
                offset: Offset(0, 6),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : const Icon(Icons.send_rounded, color: Colors.white, size: 18),
        ),
      ),
    );
  }
}
