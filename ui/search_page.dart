import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'profile_page.dart';

// --- Dark premium palette (same vibe as Feed/Profile) ---
const Color kBg = Color(0xFF0B0B12);
const Color kSurface = Color(0xFF121222);
const Color kDivider = Color(0xFF23233A);
const Color kText = Color(0xFFF2F2F7);
const Color kTextSoft = Color(0xFFB7B7C8);
const Color kAccent = Color(0xFFFF4D8D);
const Color kAccent2 = Color(0xFF7C4DFF);

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _controller = TextEditingController();
  String _query = "";

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _contains(String text, String q) {
    return text.toLowerCase().contains(q.toLowerCase());
  }

  bool _isHttpUrl(String? url) {
    if (url == null) return false;
    final u = url.trim().toLowerCase();
    return u.startsWith('http://') || u.startsWith('https://');
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim();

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
          "Search",
          style: TextStyle(
            color: kText,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
          ),
        ),
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Container(
              decoration: BoxDecoration(
                color: kSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: kDivider),
              ),
              child: TextField(
                controller: _controller,
                onChanged: (val) => setState(() => _query = val),
                style: const TextStyle(color: kText, fontSize: 14),
                cursorColor: kAccent,
                decoration: InputDecoration(
                  hintText: "Search username...",
                  hintStyle: const TextStyle(color: kTextSoft),
                  prefixIcon: const Icon(Icons.search, color: kTextSoft),
                  suffixIcon: q.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close, color: kTextSoft),
                          onPressed: () {
                            _controller.clear();
                            setState(() => _query = "");
                          },
                        ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                ),
              ),
            ),
          ),

          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .snapshots(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(
                    child: Text(
                      "Error: ${snap.error}",
                      style: const TextStyle(color: kTextSoft),
                    ),
                  );
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final all = snap.data!.docs;
                final results = q.isEmpty
                    ? all
                    : all.where((d) {
                        final data = d.data() as Map<String, dynamic>;
                        final username = (data['username'] ?? '').toString();
                        return _contains(username, q);
                      }).toList();

                if (results.isEmpty) {
                  return const Center(
                    child: Text(
                      "No users found",
                      style: TextStyle(color: kTextSoft),
                    ),
                  );
                }

                return ListView.separated(
                  itemCount: results.length,
                  separatorBuilder: (_, __) =>
                      Container(height: 1, color: kDivider),
                  itemBuilder: (context, index) {
                    final doc = results[index];
                    final data = doc.data() as Map<String, dynamic>;

                    final username = (data['username'] ?? 'user').toString();
                    final bio = (data['bio'] ?? '').toString();
                    final photoUrl = (data['photoUrl'] ?? '').toString();

                    return InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ProfilePage(uid: doc.id),
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            // Premium gradient avatar ring
                            Container(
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
                                radius: 22,
                                backgroundColor: const Color(0xFF1B1B2D),
                                backgroundImage: _isHttpUrl(photoUrl)
                                    ? NetworkImage(photoUrl)
                                    : null,
                                child: !_isHttpUrl(photoUrl)
                                    ? const Icon(Icons.person, color: kTextSoft)
                                    : null,
                              ),
                            ),

                            const SizedBox(width: 12),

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
                                  if (bio.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      bio,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: kTextSoft,
                                        fontSize: 12,
                                        height: 1.2,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 2),
                                  const Text(
                                    "",
                                    style: TextStyle(
                                      color: Color(0xFF8B8BA3),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(width: 8),
                            const Icon(Icons.chevron_right, color: kTextSoft),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
