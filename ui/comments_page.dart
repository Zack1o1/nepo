import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'profile_page.dart';

const Color kBg = Color(0xFF0B0B12);
const Color kSurface = Color(0xFF121222);
const Color kDivider = Color(0xFF23233A);
const Color kText = Color(0xFFF2F2F7);
const Color kTextSoft = Color(0xFFB7B7C8);
const Color kAccent = Color(0xFFFF4D8D);
const Color kAccent2 = Color(0xFF7C4DFF);

class CommentsPage extends StatefulWidget {
  final String postId;

  const CommentsPage({super.key, required this.postId});

  @override
  State<CommentsPage> createState() => _CommentsPageState();
}

class _CommentsPageState extends State<CommentsPage> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  bool _sending = false;
  String? _error;

  String? _replyToCommentId;
  String? _replyToUsername;

  final Map<String, bool> _showReplies = {};
  bool _inputFocused = false;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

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
    if (u.startsWith('@')) return u.substring(1);
    return u;
  }

  Future<Map<String, dynamic>> _getMyUser() async {
    final user = FirebaseAuth.instance.currentUser!;
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    return userDoc.data() ?? {};
  }

  Future<String> _getPostOwnerUid() async {
    final postDoc = await FirebaseFirestore.instance
        .collection('posts')
        .doc(widget.postId)
        .get();
    return (postDoc.data()?['uid'] ?? '').toString();
  }

  Future<Map<String, dynamic>> _getUserByUid(String uid) async {
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .get();
    return doc.data() ?? {};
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
      final myUid = _uid!;
      final me = await _getMyUser();
      final username = _cleanUsername((me['username'] ?? 'user').toString());
      final now = FieldValue.serverTimestamp();

      if (_replyToCommentId == null) {
        await FirebaseFirestore.instance
            .collection('posts')
            .doc(widget.postId)
            .collection('comments')
            .add({
              'uid': myUid,
              'username': username,
              'text': text,
              'createdAt': now,
            });
      } else {
        await FirebaseFirestore.instance
            .collection('posts')
            .doc(widget.postId)
            .collection('comments')
            .doc(_replyToCommentId)
            .collection('replies')
            .add({
              'uid': myUid,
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
    final myUid = _uid;
    if (myUid == null) return;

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
                  fontWeight: FontWeight.w800,
                ),
              ),
              onTap: () async {
                Navigator.pop(context);

                final base = FirebaseFirestore.instance
                    .collection('posts')
                    .doc(widget.postId)
                    .collection('comments')
                    .doc(commentId);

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
        .collection('posts')
        .doc(widget.postId)
        .collection('comments')
        .orderBy('createdAt', descending: false)
        .snapshots();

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
          "Comments",
          style: TextStyle(
            color: kText,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.2,
          ),
        ),
      ),
      body: Column(
        children: [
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

                return FutureBuilder<String>(
                  future: _getPostOwnerUid(),
                  builder: (context, ownerSnap) {
                    final postOwnerUid = ownerSnap.data ?? '';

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
                            _uid != null &&
                            (_uid == commentUid || _uid == postOwnerUid);

                        final show = _showReplies[commentId] ?? false;

                        return Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                12,
                                12,
                                12,
                                10,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FutureBuilder<Map<String, dynamic>>(
                                    future: _getUserByUid(commentUid),
                                    builder: (context, uSnap) {
                                      final u = uSnap.data ?? {};
                                      final photoUrl = (u['photoUrl'] ?? '')
                                          .toString();

                                      return GestureDetector(
                                        onTap: () => _openProfile(commentUid),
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
                                                onTap: () =>
                                                    _openProfile(commentUid),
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
                                          Row(
                                            children: [
                                              GestureDetector(
                                                onTap: () => _setReply(
                                                  commentId,
                                                  username,
                                                ),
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
                                    .collection('posts')
                                    .doc(widget.postId)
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                            (rd['username'] ?? 'user')
                                                .toString(),
                                          );
                                          final rText = (rd['text'] ?? '')
                                              .toString();
                                          final rTime = _timeAgo(
                                            rd['createdAt'],
                                          );

                                          final canDeleteReply =
                                              _uid != null &&
                                              (_uid == rUid ||
                                                  _uid == postOwnerUid);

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
                                                  future: _getUserByUid(rUid),
                                                  builder: (context, uSnap) {
                                                    final u = uSnap.data ?? {};
                                                    final photoUrl =
                                                        (u['photoUrl'] ?? '')
                                                            .toString();

                                                    return GestureDetector(
                                                      onTap: () =>
                                                          _openProfile(rUid),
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
                                                              onTap: () =>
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
                                                                    fontSize:
                                                                        10,
                                                                  ),
                                                            ),
                                                          ],
                                                        ),
                                                        const SizedBox(
                                                          height: 5,
                                                        ),
                                                        Text(
                                                          rText,
                                                          style:
                                                              const TextStyle(
                                                                color: kText,
                                                                fontSize: 13,
                                                                height: 1.25,
                                                              ),
                                                        ),
                                                        const SizedBox(
                                                          height: 7,
                                                        ),
                                                        GestureDetector(
                                                          onTap: () =>
                                                              _setReply(
                                                                commentId,
                                                                rUser,
                                                              ),
                                                          child: const Text(
                                                            "Reply",
                                                            style: TextStyle(
                                                              color: kTextSoft,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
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
                );
              },
            ),
          ),

          // Reply banner (premium dark)
          if (_replyToCommentId != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              decoration: BoxDecoration(
                color: const Color(0xFF0F0F1C),
                border: const Border(top: BorderSide(color: kDivider)),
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

          // Input bar (no blue)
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
                    future: _uid == null ? null : _getUserByUid(_uid!),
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
                        enableInteractiveSelection: true,
                        decoration: InputDecoration(
                          hintText: _replyToCommentId == null
                              ? "Add a comment..."
                              : "Write a reply...",
                          hintStyle: const TextStyle(color: kTextSoft),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          focusedErrorBorder: InputBorder.none,
                          isCollapsed: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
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
    );
  }
}

// --------- UI pieces ---------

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
