import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../services/cloudinary_service.dart';

// --- Dark premium palette ---
const Color kBg = Color(0xFF0B0B12);
const Color kSurface = Color(0xFF121222);
const Color kDivider = Color(0xFF23233A);
const Color kText = Color(0xFFF2F2F7);
const Color kTextSoft = Color(0xFFB7B7C8);
const Color kAccent = Color(0xFFFF4D8D);
const Color kAccent2 = Color(0xFF7C4DFF);

enum CreateType { post, reel }

class CreatePostPage extends StatefulWidget {
  const CreatePostPage({super.key});

  @override
  State<CreatePostPage> createState() => _CreatePostPageState();
}

class _CreatePostPageState extends State<CreatePostPage> {
  final _captionController = TextEditingController();
  final _captionFocus = FocusNode();
  final _picker = ImagePicker();

  CreateType _type = CreateType.post;

  File? _selectedImage;
  File? _selectedVideo;
  VideoPlayerController? _videoController;

  bool _uploading = false;
  String? _error;
  bool _captionFocused = false;

  @override
  void initState() {
    super.initState();
    _captionFocus.addListener(() {
      if (!mounted) return;
      setState(() => _captionFocused = _captionFocus.hasFocus);
    });
  }

  Future<void> _disposeVideo() async {
    try {
      await _videoController?.pause();
      await _videoController?.dispose();
    } catch (_) {}
    _videoController = null;
  }

  Future<void> _pickImageFromGallery() async {
    setState(() => _error = null);

    try {
      final xfile = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1440,
      );
      if (xfile == null) return;

      await _disposeVideo();

      setState(() {
        _type = CreateType.post;
        _selectedImage = File(xfile.path);
        _selectedVideo = null;
      });
    } catch (e) {
      setState(() => _error = "Failed to pick image: $e");
    }
  }

  Future<void> _pickVideoFromGallery() async {
    setState(() => _error = null);

    try {
      final xfile = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(seconds: 60),
      );
      if (xfile == null) return;

      _selectedImage = null;

      final file = File(xfile.path);
      await _disposeVideo();

      final vc = VideoPlayerController.file(file);
      await vc.initialize();
      vc.setLooping(true);
      await vc.play();

      setState(() {
        _type = CreateType.reel;
        _selectedVideo = file;
        _videoController = vc;
      });
    } catch (e) {
      setState(() => _error = "Failed to pick video: $e");
    }
  }

  void _showPickSheet() {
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
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Upload",
                  style: TextStyle(
                    color: kText,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: kText),
              title: const Text(
                "Choose photo",
                style: TextStyle(color: kText, fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                "Post (image)",
                style: TextStyle(color: kTextSoft),
              ),
              onTap: () {
                Navigator.pop(context);
                _pickImageFromGallery();
              },
            ),
            const Divider(height: 1, color: kDivider),
            ListTile(
              leading: const Icon(Icons.video_library_outlined, color: kText),
              title: const Text(
                "Choose video",
                style: TextStyle(color: kText, fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                "Reel (video)",
                style: TextStyle(color: kTextSoft),
              ),
              onTap: () {
                Navigator.pop(context);
                _pickVideoFromGallery();
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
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

  Future<void> _upload() async {
    final caption = _captionController.text.trim();
    final isPost = _type == CreateType.post;
    final isReel = _type == CreateType.reel;

    if (_uploading) return;

    if (isPost && _selectedImage == null) {
      setState(() => _error = "Please choose a photo first");
      return;
    }
    if (isReel && _selectedVideo == null) {
      setState(() => _error = "Please choose a video first");
      return;
    }

    setState(() {
      _uploading = true;
      _error = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser!;
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      final userData = userDoc.data() ?? {};
      final username = (userData['username'] ?? 'user').toString();
      final myPhotoUrl = (userData['photoUrl'] ?? '').toString();

      if (isPost) {
        final imageUrl = await CloudinaryService.uploadImage(_selectedImage!);

        await FirebaseFirestore.instance.collection('posts').add({
          'uid': user.uid,
          'username': username,
          'userPhotoUrl': myPhotoUrl,
          'caption': caption,
          'imageUrl': imageUrl,
          'createdAt': FieldValue.serverTimestamp(),
          'likeCount': 0,
        });
      } else {
        final videoUrl = await CloudinaryService.uploadVideo(_selectedVideo!);

        await FirebaseFirestore.instance.collection('reels').add({
          'uid': user.uid,
          'username': username,
          'userPhotoUrl': myPhotoUrl,
          'caption': caption,
          'videoUrl': videoUrl,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      if (!mounted) return;

      _showPremiumSnack("Uploaded successfully");

      _captionController.clear();
      await _disposeVideo();

      setState(() {
        _selectedImage = null;
        _selectedVideo = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = "Upload failed: $e");
    } finally {
      if (!mounted) return;
      setState(() => _uploading = false);
    }
  }

  @override
  void dispose() {
    _captionController.dispose();
    _captionFocus.dispose();
    _disposeVideo();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canUpload =
        !_uploading &&
        ((_type == CreateType.post && _selectedImage != null) ||
            (_type == CreateType.reel && _selectedVideo != null));

    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: kText),
        title: Text(
          _type == CreateType.post ? "New post" : "New reel",
          style: const TextStyle(
            color: kText,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton(
              onPressed: canUpload ? _upload : null,
              child: _uploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Text(
                      "Upload",
                      style: TextStyle(
                        color: canUpload ? Colors.white : kTextSoft,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Preview
          GestureDetector(
            onTap: _uploading ? null : _showPickSheet,
            child: _buildPreview(),
          ),

          const SizedBox(height: 14),

          // Caption
          _GradientField(
            focused: _captionFocused,
            child: TextField(
              focusNode: _captionFocus,
              controller: _captionController,
              maxLines: 4,
              style: const TextStyle(color: kText, fontSize: 14),
              cursorColor: kAccent,
              decoration: InputDecoration(
                hintText: _type == CreateType.post
                    ? "Write a caption..."
                    : "Write a reel caption...",
                hintStyle: const TextStyle(color: kTextSoft),
                border: InputBorder.none,
                isCollapsed: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
              ),
            ),
          ),

          // ✅ NEW: gradient upload button under caption
          const SizedBox(height: 14),
          _GradientButton(
            enabled: canUpload,
            loading: _uploading,
            text: "Upload",
            onTap: canUpload ? _upload : null,
          ),

          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          ],
        ],
      ),
    );
  }

  Widget _buildPreview() {
    final isPost = _type == CreateType.post;

    if (isPost) {
      return AspectRatio(
        aspectRatio: 1,
        child: Container(
          decoration: BoxDecoration(
            color: kSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kDivider),
          ),
          clipBehavior: Clip.antiAlias,
          child: _selectedImage == null
              ? const _EmptyPreview(
                  icon: Icons.add_photo_alternate_outlined,
                  title: "Tap to choose a photo",
                  subtitle: "Post (image)",
                )
              : Image.file(_selectedImage!, fit: BoxFit.cover),
        ),
      );
    }

    return AspectRatio(
      aspectRatio: 9 / 16,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: kDivider),
        ),
        clipBehavior: Clip.antiAlias,
        child: _videoController == null
            ? const _EmptyPreview(
                icon: Icons.video_library_outlined,
                title: "Tap to choose a video",
                subtitle: "Reel (video)",
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: _videoController!.value.size.width,
                      height: _videoController!.value.size.height,
                      child: VideoPlayer(_videoController!),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: IconButton(
                      onPressed: () {
                        setState(() {
                          if (_videoController!.value.isPlaying) {
                            _videoController!.pause();
                          } else {
                            _videoController!.play();
                          }
                        });
                      },
                      icon: Icon(
                        _videoController!.value.isPlaying
                            ? Icons.pause_circle_filled
                            : Icons.play_circle_fill,
                        color: Colors.white,
                        size: 44,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _GradientField extends StatelessWidget {
  final bool focused;
  final Widget child;

  const _GradientField({required this.focused, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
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
          borderRadius: BorderRadius.circular(13),
        ),
        child: child,
      ),
    );
  }
}

class _GradientButton extends StatelessWidget {
  final bool enabled;
  final bool loading;
  final String text;
  final VoidCallback? onTap;

  const _GradientButton({
    required this.enabled,
    required this.loading,
    required this.text,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          height: 50,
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
                blurRadius: 12,
                offset: Offset(0, 8),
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
              : Text(
                  text,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.2,
                    fontSize: 15,
                  ),
                ),
        ),
      ),
    );
  }
}

class _EmptyPreview extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _EmptyPreview({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 44, color: kText),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(color: kText, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(color: kTextSoft, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
