import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'feed_page.dart';
import 'reels_page.dart';
import 'search_page.dart';
import 'create_post_page.dart';
import 'profile_page.dart';

// Use same dark palette
const Color kBg = Color(0xFF0B0B12);
const Color kSurface = Color(0xFF121222);
const Color kAccent = Color(0xFFFF4D8D);
const Color kAccent2 = Color(0xFF7C4DFF);

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;

  final List<Widget> _pages = const [
    FeedPage(),
    ReelsPage(),
    SearchPage(),
    CreatePostPage(),
    ProfilePage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: _pages[_currentIndex],
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: kSurface,
          border: Border(top: BorderSide(color: Color(0xFF23233A), width: 1)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: SafeArea(
          top: false,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _navItem(icon: Icons.home_rounded, index: 0),
              _navItem(icon: Icons.movie_creation_outlined, index: 1),
              _centerAddButton(),
              _navItem(icon: Icons.search_rounded, index: 2),
              _profileNavItem(index: 4),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem({required IconData icon, required int index}) {
    final isSelected = _currentIndex == index;

    return IconButton(
      onPressed: () => setState(() => _currentIndex = index),
      icon: Icon(
        icon,
        size: 26,
        color: isSelected ? Colors.white : Colors.white70,
      ),
    );
  }

  Widget _centerAddButton() {
    return GestureDetector(
      onTap: () => setState(() => _currentIndex = 3),
      child: Container(
        width: 56,
        height: 56,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: [kAccent, kAccent2],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: const Icon(Icons.add, size: 30, color: Colors.white),
      ),
    );
  }

  Widget _profileNavItem({required int index}) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      return const Icon(Icons.person_outline, color: Colors.white70);
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .snapshots(),
      builder: (context, snap) {
        final photoUrl =
            (snap.data?.data() as Map<String, dynamic>? ?? {})['photoUrl']
                ?.toString();

        final isSelected = _currentIndex == index;

        return GestureDetector(
          onTap: () => setState(() => _currentIndex = index),
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: isSelected
                  ? const LinearGradient(colors: [kAccent, kAccent2])
                  : null,
            ),
            child: CircleAvatar(
              radius: 14,
              backgroundColor: Colors.grey.shade300,
              backgroundImage: (photoUrl != null && photoUrl.startsWith('http'))
                  ? NetworkImage(photoUrl)
                  : null,
              child: (photoUrl == null || !photoUrl.startsWith('http'))
                  ? const Icon(Icons.person, size: 16)
                  : null,
            ),
          ),
        );
      },
    );
  }
}
