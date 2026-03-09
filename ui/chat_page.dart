import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/chat_service.dart';
import '../services/cloudinary_service.dart';
import '../services/simple_crypto_service.dart';
import 'profile_page.dart';

const Color kBg = Color(0xFF0B0B12);
const Color kSurface = Color(0xFF121222);
const Color kDivider = Color(0xFF23233A);
const Color kText = Color(0xFFF2F2F7);
const Color kTextSoft = Color(0xFFB7B7C8);
const Color kAccent = Color(0xFFFF4D8D);
const Color kAccent2 = Color(0xFF7C4DFF);

class ChatPage extends StatefulWidget {
  final String otherUid;

  const ChatPage({super.key, required this.otherUid});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _picker = ImagePicker();

  bool _sending = false;
  bool _uploadingImage = false;
  bool _inputFocused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (!mounted) return;
      setState(() => _inputFocused = _focusNode.hasFocus);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  String _cleanUsername(String username) {
    final u = username.trim();
    return u.startsWith('@') ? u.substring(1) : u;
  }

  String _timeShort(dynamic ts) {
    try {
      if (ts == null) return "";
      final dt = (ts as Timestamp).toDate();
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 1) return "now";
      if (diff.inMinutes < 60) return "${diff.inMinutes}m";
      if (diff.inHours < 24) return "${diff.inHours}h";
      return "${dt.day}/${dt.month}/${dt.year}";
    } catch (_) {
      return "";
    }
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

  Future<void> _sendText(ChatService chatService) async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() => _sending = true);
    try {
      await chatService.sendText(otherUid: widget.otherUid, text: text);
      _controller.clear();
      FocusScope.of(context).unfocus();
    } catch (_) {
      if (!mounted) return;
      _showPremiumSnack("Failed to send");
    } finally {
      if (!mounted) return;
      setState(() => _sending = false);
    }
  }

  Future<void> _pickAndSendImage(ChatService chatService) async {
    if (_uploadingImage) return;

    try {
      final xfile = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1440,
      );
      if (xfile == null) return;

      setState(() => _uploadingImage = true);

      final url = await CloudinaryService.uploadImage(File(xfile.path));
      await chatService.sendImage(otherUid: widget.otherUid, imageUrl: url);
    } catch (_) {
      if (!mounted) return;
      _showPremiumSnack("Image send failed");
    } finally {
      if (!mounted) return;
      setState(() => _uploadingImage = false);
    }
  }

  Future<void> _showReactionsSheet({
    required ChatService chatService,
    required String messageId,
  }) async {
    final emojis = ["❤️", "😂", "😮", "😢", "😡", "🔥"];

    final chosen = await showModalBottomSheet<String?>(
      context: context,
      backgroundColor: Colors.transparent,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Container(
            decoration: BoxDecoration(
              color: kSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: kDivider),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: emojis
                  .map(
                    (e) => InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => Navigator.pop(context, e),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(e, style: const TextStyle(fontSize: 22)),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
      ),
    );

    if (chosen == null) return;

    await chatService.reactToMessage(
      otherUid: widget.otherUid,
      messageId: messageId,
      emoji: chosen,
    );
  }

  @override
  Widget build(BuildContext context) {
    final chatService = ChatService();
    final chatId = chatService.chatIdFor(widget.otherUid);
    final chatRef = FirebaseFirestore.instance.collection('chats').doc(chatId);

    // keep seen updated
    chatService.markSeen(widget.otherUid);

    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: kText),
        titleSpacing: 0,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF151526), Color(0x000B0B12)],
            ),
          ),
        ),
        title: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(widget.otherUid)
              .snapshots(),
          builder: (context, snap) {
            final data = snap.data?.data() as Map<String, dynamic>? ?? {};
            final username = _cleanUsername(
              (data['username'] ?? 'user').toString(),
            );
            final photoUrl = (data['photoUrl'] ?? '').toString();

            return Row(
              children: [
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProfilePage(uid: widget.otherUid),
                      ),
                    );
                  },
                  child: _GradientAvatar(photoUrl: photoUrl, radius: 16),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    username,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: kText,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<DocumentSnapshot>(
              stream: chatRef.snapshots(),
              builder: (context, chatSnap) {
                if (chatSnap.hasError) {
                  return const Center(
                    child: Text(
                      "Sorry, something went wrong",
                      style: TextStyle(color: kTextSoft),
                    ),
                  );
                }
                if (!chatSnap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!chatSnap.data!.exists) {
                  return const Center(
                    child: Text("Say hi", style: TextStyle(color: kTextSoft)),
                  );
                }

                final chatData =
                    chatSnap.data!.data() as Map<String, dynamic>? ?? {};
                final seenAt =
                    (chatData['seenAt'] as Map?)?.cast<String, dynamic>() ?? {};
                final otherSeen = seenAt[widget.otherUid];

                Timestamp? otherSeenTs;
                if (otherSeen is Timestamp) otherSeenTs = otherSeen;

                return StreamBuilder<QuerySnapshot>(
                  stream: chatService.messagesStream(chatId),
                  builder: (context, msgSnap) {
                    if (msgSnap.hasError) {
                      return const Center(
                        child: Text(
                          "Sorry, something went wrong",
                          style: TextStyle(color: kTextSoft),
                        ),
                      );
                    }
                    if (!msgSnap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final msgs = msgSnap.data!.docs;
                    if (msgs.isEmpty) {
                      return const Center(
                        child: Text(
                          "Say hi",
                          style: TextStyle(color: kTextSoft),
                        ),
                      );
                    }

                    // seen indicator logic
                    final newestDoc = msgs.first;
                    final newestData = newestDoc.data() as Map<String, dynamic>;
                    final newestSender = (newestData['senderId'] ?? '')
                        .toString();
                    final newestCreatedAt = newestData['createdAt'];

                    Timestamp? newestCreatedTs;
                    if (newestCreatedAt is Timestamp)
                      newestCreatedTs = newestCreatedAt;

                    final iSentLast = newestSender == chatService.myUid;
                    final otherHasSeenLast =
                        iSentLast &&
                        newestCreatedTs != null &&
                        otherSeenTs != null &&
                        otherSeenTs.millisecondsSinceEpoch >=
                            newestCreatedTs.millisecondsSinceEpoch;

                    return ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      itemCount: msgs.length,
                      itemBuilder: (context, index) {
                        final doc = msgs[index];
                        final m = doc.data() as Map<String, dynamic>;

                        final senderId = (m['senderId'] ?? '').toString();
                        final type = (m['type'] ?? 'text').toString();
                        final isMe = senderId == chatService.myUid;
                        final createdAt = m['createdAt'];
                        final time = _timeShort(createdAt);

                        final isNewest = index == 0;
                        final showSeen = isNewest && otherHasSeenLast;

                        final reactions =
                            (m['reactions'] as Map?)?.cast<String, dynamic>() ??
                            {};
                        final myReaction = reactions[chatService.myUid]
                            ?.toString();

                        return _MessageItem(
                          isMe: isMe,
                          type: type,
                          encryptedText: (m['encryptedText'] ?? '').toString(),
                          imageUrl: (m['imageUrl'] ?? '').toString(),
                          time: time,
                          showSeen: showSeen,
                          reactionEmoji: myReaction,
                          onLongPress: () => _showReactionsSheet(
                            chatService: chatService,
                            messageId: doc.id,
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),

          // Input bar (radius 4 + focus gradient border)
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
              decoration: const BoxDecoration(
                color: kBg,
                border: Border(top: BorderSide(color: kDivider)),
              ),
              child: Row(
                children: [
                  _CircleIcon(
                    icon: Icons.image_outlined,
                    onTap: _uploadingImage
                        ? null
                        : () => _pickAndSendImage(chatService),
                    loading: _uploadingImage,
                  ),
                  const SizedBox(width: 8),

                  Expanded(
                    child: _GradientFocusShell(
                      focused: _inputFocused,
                      radius: 4,
                      child: TextField(
                        controller: _controller,
                        focusNode: _focusNode,
                        minLines: 1,
                        maxLines: 4,
                        style: const TextStyle(color: kText, fontSize: 14),
                        cursorColor: kAccent,
                        decoration: const InputDecoration(
                          hintText: "Message...",
                          hintStyle: TextStyle(color: kTextSoft),
                          border: InputBorder.none,

                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          focusedErrorBorder: InputBorder.none,
                          isCollapsed: true,

                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 12,
                          ),
                        ),
                        onSubmitted: (_) => _sendText(chatService),
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  _GradientSendIcon(
                    loading: _sending,
                    onTap: _sending ? null : () => _sendText(chatService),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------- UI pieces ----------------

class _MessageItem extends StatelessWidget {
  final bool isMe;
  final String type; // text/image
  final String encryptedText;
  final String imageUrl;
  final String time;
  final bool showSeen;
  final String? reactionEmoji;
  final VoidCallback onLongPress;

  const _MessageItem({
    required this.isMe,
    required this.type,
    required this.encryptedText,
    required this.imageUrl,
    required this.time,
    required this.showSeen,
    required this.reactionEmoji,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final bubble = type == 'image'
        ? ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: 1,
              child: Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: const Color(0xFF1A1A2B),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.broken_image_outlined,
                    color: kTextSoft,
                  ),
                ),
              ),
            ),
          )
        : Text(
            SimpleCryptoService.instance.decryptText(encryptedText),
            style: TextStyle(
              color: isMe ? Colors.white : kText,
              fontSize: 14,
              height: 1.25,
            ),
          );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: isMe
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onLongPress: onLongPress,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    constraints: const BoxConstraints(maxWidth: 290),
                    padding: type == 'image'
                        ? const EdgeInsets.all(2)
                        : const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                    decoration: BoxDecoration(
                      color: type == 'image'
                          ? Colors.transparent
                          : (isMe
                                ? (const Color.fromARGB(198, 255, 77, 142))
                                : const Color(0xFF1A1A2B)),
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(18),
                        topRight: const Radius.circular(18),
                        bottomLeft: isMe
                            ? const Radius.circular(18)
                            : const Radius.circular(6),
                        bottomRight: isMe
                            ? const Radius.circular(6)
                            : const Radius.circular(18),
                      ),
                      border: type == 'image'
                          ? Border.all(color: kDivider)
                          : null,
                    ),
                    child: bubble,
                  ),

                  // reaction pill (my reaction only, simple)
                  if (reactionEmoji != null && reactionEmoji!.isNotEmpty)
                    Positioned(
                      bottom: -10,
                      right: isMe ? 6 : null,
                      left: isMe ? null : 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F0F1C),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: kDivider),
                        ),
                        child: Text(
                          reactionEmoji!,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (time.isNotEmpty)
                  Text(
                    time,
                    style: const TextStyle(fontSize: 10, color: kTextSoft),
                  ),
                if (showSeen) ...[
                  const SizedBox(width: 8),
                  const Text(
                    "Seen",
                    style: TextStyle(fontSize: 10, color: kTextSoft),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final bool loading;

  const _CircleIcon({
    required this.icon,
    required this.onTap,
    required this.loading,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      width: 44,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Center(
          child: loading
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : Icon(icon, color: kTextSoft),
        ),
      ),
    );
  }
}

class _GradientSendIcon extends StatelessWidget {
  final bool loading;
  final VoidCallback? onTap;

  const _GradientSendIcon({required this.loading, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.55 : 1,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 44,
          width: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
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

class _GradientFocusShell extends StatelessWidget {
  final bool focused;
  final double radius;
  final Widget child;

  const _GradientFocusShell({
    required this.focused,
    required this.radius,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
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
          borderRadius: BorderRadius.circular(radius - 1),
        ),
        child: child,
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
            ? Icon(Icons.person, size: radius, color: kTextSoft)
            : null,
      ),
    );
  }
}
