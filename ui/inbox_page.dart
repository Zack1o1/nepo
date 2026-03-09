import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/chat_service.dart';
import '../services/simple_crypto_service.dart';
import 'chat_page.dart';

// --- Dark premium palette ---
const Color kBg = Color(0xFF0B0B12);
const Color kSurface = Color(0xFF121222);
const Color kDivider = Color(0xFF23233A);
const Color kText = Color(0xFFF2F2F7);
const Color kTextSoft = Color(0xFFB7B7C8);
const Color kAccent = Color(0xFFFF4D8D);
const Color kAccent2 = Color(0xFF7C4DFF);

class InboxPage extends StatelessWidget {
  const InboxPage({super.key});

  String _timeShort(dynamic ts) {
    try {
      if (ts == null) return "";
      final dt = (ts as Timestamp).toDate();
      final now = DateTime.now();
      final diff = now.difference(dt);

      if (diff.inMinutes < 1) return "now";
      if (diff.inMinutes < 60) return "${diff.inMinutes}m";
      if (diff.inHours < 24) return "${diff.inHours}h";
      if (diff.inDays < 7) return "${diff.inDays}d";

      return "${dt.day}/${dt.month}/${dt.year}";
    } catch (_) {
      return "";
    }
  }

  String _cleanUsername(String username) {
    final u = username.trim();
    return u.startsWith('@') ? u.substring(1) : u;
  }

  @override
  Widget build(BuildContext context) {
    final chatService = ChatService();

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
          "Messages",
          style: TextStyle(
            color: kText,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.2,
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: chatService.inboxStream(),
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

          final chats = snap.data!.docs;
          if (chats.isEmpty) {
            return const Center(
              child: Text(
                "No conversations yet",
                style: TextStyle(color: kTextSoft),
              ),
            );
          }

          chats.sort((a, b) {
            final ad = a.data() as Map<String, dynamic>;
            final bd = b.data() as Map<String, dynamic>;
            final at = ad['updatedAt'];
            final bt = bd['updatedAt'];
            final aMs = (at is Timestamp) ? at.millisecondsSinceEpoch : 0;
            final bMs = (bt is Timestamp) ? bt.millisecondsSinceEpoch : 0;
            return bMs.compareTo(aMs);
          });

          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 6),
            itemCount: chats.length,
            separatorBuilder: (_, __) => const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: Divider(height: 1, color: kDivider),
            ),
            itemBuilder: (context, index) {
              final doc = chats[index];
              final data = doc.data() as Map<String, dynamic>;

              final members =
                  (data['members'] as List<dynamic>?)
                      ?.map((e) => e.toString())
                      .toList() ??
                  [];

              final otherUid = members.firstWhere(
                (id) => id != chatService.myUid,
                orElse: () => "",
              );

              final lastSenderId = (data['lastSenderId'] ?? '').toString();
              final updatedAt = data['updatedAt'];

              // preview supports text or image
              final lastType = (data['lastMessageType'] ?? 'text').toString();
              final lastEnc = (data['lastMessageEnc'] ?? '').toString();

              String preview;
              if (lastType == 'image') {
                preview = "Photo";
              } else {
                preview = lastEnc.isEmpty
                    ? ""
                    : SimpleCryptoService.instance.decryptText(lastEnc);
              }
              if (preview.isEmpty) preview = "...";

              final timeText = _timeShort(updatedAt);

              final seenAt =
                  (data['seenAt'] as Map?)?.cast<String, dynamic>() ?? {};
              final mySeen = seenAt[chatService.myUid];

              int mySeenMs = 0;
              if (mySeen is Timestamp) mySeenMs = mySeen.millisecondsSinceEpoch;

              int updatedMs = 0;
              if (updatedAt is Timestamp)
                updatedMs = updatedAt.millisecondsSinceEpoch;

              final isUnread =
                  otherUid.isNotEmpty &&
                  lastSenderId == otherUid &&
                  mySeenMs < updatedMs;

              return FutureBuilder<DocumentSnapshot>(
                future: otherUid.isEmpty
                    ? null
                    : FirebaseFirestore.instance
                          .collection('users')
                          .doc(otherUid)
                          .get(),
                builder: (context, userSnap) {
                  final userData =
                      userSnap.data?.data() as Map<String, dynamic>? ?? {};
                  final username = _cleanUsername(
                    (userData['username'] ?? 'user').toString(),
                  );
                  final photoUrl = (userData['photoUrl'] ?? '').toString();

                  return InkWell(
                    onTap: otherUid.isEmpty
                        ? null
                        : () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ChatPage(otherUid: otherUid),
                              ),
                            );
                          },
                    child: Container(
                      color: Colors.transparent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          // Avatar
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              _GradientAvatar(photoUrl: photoUrl, radius: 28),
                              if (isUnread)
                                Positioned(
                                  right: -2,
                                  bottom: -2,
                                  child: Container(
                                    width: 14,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: const LinearGradient(
                                        colors: [kAccent, kAccent2],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      border: Border.all(color: kBg, width: 2),
                                    ),
                                  ),
                                ),
                            ],
                          ),

                          const SizedBox(width: 12),

                          // Name
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  username,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: kText,
                                    fontWeight: isUnread
                                        ? FontWeight.w900
                                        : FontWeight.w800,
                                    fontSize: 15,
                                    letterSpacing: 0.1,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  lastSenderId == chatService.myUid
                                      ? "You: $preview"
                                      : preview,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isUnread ? kText : kTextSoft,
                                    fontWeight: isUnread
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(width: 10),

                          // Time
                          Text(
                            timeText,
                            style: const TextStyle(
                              color: kTextSoft,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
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
            ? Icon(Icons.person, size: radius * 0.9, color: kTextSoft)
            : null,
      ),
    );
  }
}
