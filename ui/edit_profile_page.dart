import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/cloudinary_service.dart';

const Color kBg = Color(0xFF0B0B12);
const Color kSurface = Color(0xFF121222);
const Color kDivider = Color(0xFF23233A);
const Color kText = Color(0xFFF2F2F7);
const Color kTextSoft = Color(0xFFB7B7C8);
const Color kAccent = Color(0xFFFF4D8D);
const Color kAccent2 = Color(0xFF7C4DFF);

class EditProfilePage extends StatefulWidget {
  final String uid;
  final String currentUsername;
  final String currentBio;

  const EditProfilePage({
    super.key,
    required this.uid,
    required this.currentUsername,
    required this.currentBio,
  });

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _usernameController = TextEditingController();
  final _bioController = TextEditingController();
  final _picker = ImagePicker();

  bool _saving = false;
  String? _error;

  String? _photoUrl; // current from Firestore
  File? _newPhotoFile; // picked but not uploaded yet

  bool _isHttpUrl(String? url) {
    if (url == null) return false;
    final u = url.trim().toLowerCase();
    return u.startsWith('http://') || u.startsWith('https://');
  }

  @override
  void initState() {
    super.initState();
    _usernameController.text = widget.currentUsername;
    _bioController.text = widget.currentBio;
    _loadUser();
  }

  Future<void> _loadUser() async {
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(widget.uid)
        .get();
    final data = doc.data() ?? {};
    if (!mounted) return;
    setState(() => _photoUrl = data['photoUrl']?.toString());
  }

  void _showPickSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: kSurface,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: kText),
              title: const Text(
                "Choose from gallery",
                style: TextStyle(color: kText),
              ),
              onTap: () {
                Navigator.pop(context);
                _pickPhoto(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: kText),
              title: const Text("Take a photo", style: TextStyle(color: kText)),
              onTap: () {
                Navigator.pop(context);
                _pickPhoto(ImageSource.camera);
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (_saving) return;
    setState(() => _error = null);

    try {
      final xfile = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1024,
      );
      if (xfile == null) return;

      setState(() => _newPhotoFile = File(xfile.path));
    } catch (e) {
      setState(() => _error = "Failed to pick photo: $e");
    }
  }

  Future<void> _save() async {
    if (_saving) return;

    final username = _usernameController.text.trim();
    final bio = _bioController.text.trim();

    if (username.isEmpty) {
      setState(() => _error = "Username cannot be empty");
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      String finalPhotoUrl = _photoUrl ?? '';

      // Upload new profile photo to Cloudinary if selected
      if (_newPhotoFile != null) {
        finalPhotoUrl = await CloudinaryService.uploadImage(_newPhotoFile!);
      }

      await FirebaseFirestore.instance.collection('users').doc(widget.uid).set({
        'username': username,
        'bio': bio,
        'photoUrl': finalPhotoUrl,
      }, SetOptions(merge: true));

      if (!mounted) return;

      // Premium success snackbar
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: kSurface,
          behavior: SnackBarBehavior.floating,
          elevation: 0,
          content: Row(
            children: const [
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  "Profile saved successfully",
                  style: TextStyle(color: kText, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 2),
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = "Failed to save: $e");
    } finally {
      if (!mounted) return;
      setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final avatarWidget = _newPhotoFile != null
        ? Image.file(_newPhotoFile!, fit: BoxFit.cover)
        : (_isHttpUrl(_photoUrl)
              ? Image.network(_photoUrl!, fit: BoxFit.cover)
              : null);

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
          "Edit profile",
          style: TextStyle(color: kText, fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: TextButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: kAccent,
                      ),
                    )
                  : const Text(
                      "Save",
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: kAccent,
                      ),
                    ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
        children: [
          Center(
            child: GestureDetector(
              onTap: _saving ? null : _showPickSheet,
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [kAccent2, kAccent],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    padding: const EdgeInsets.all(2.5),
                    child: Container(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: kSurface,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child:
                          avatarWidget ??
                          const Center(
                            child: Icon(
                              Icons.person,
                              size: 56,
                              color: kTextSoft,
                            ),
                          ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: kSurface,
                      shape: BoxShape.circle,
                      border: Border.all(color: kDivider, width: 1),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.edit, size: 16, color: kText),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          _PremiumField(
            label: "Username",
            controller: _usernameController,
            enabled: !_saving,
          ),
          const SizedBox(height: 12),
          _PremiumField(
            label: "Bio",
            controller: _bioController,
            enabled: !_saving,
            maxLines: 3,
          ),

          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          ],

          const SizedBox(height: 18),

          SizedBox(
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kSurface,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                  side: const BorderSide(color: kDivider),
                ),
              ),
              onPressed: _saving ? null : _save,
              child: const Text(
                "Save",
                style: TextStyle(color: kText, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PremiumField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool enabled;
  final int maxLines;

  const _PremiumField({
    required this.label,
    required this.controller,
    required this.enabled,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      maxLines: maxLines,
      style: const TextStyle(color: kText, fontWeight: FontWeight.w600),
      cursorColor: kAccent,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: kTextSoft),
        filled: true,
        fillColor: kSurface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: const BorderSide(color: kDivider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: const BorderSide(color: kAccent, width: 1.4),
        ),
      ),
    );
  }
}
