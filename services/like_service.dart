import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class LikeService {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String? get _uid => _auth.currentUser?.uid;

  Stream<bool> isLikedStream(String postId) {
    final uid = _uid;
    if (uid == null) return Stream.value(false);

    return _db
        .collection('posts')
        .doc(postId)
        .collection('likes')
        .doc(uid)
        .snapshots()
        .map((doc) => doc.exists);
  }


  Future<void> toggleLike(String postId) async {
    final uid = _uid;
    if (uid == null) return;

    final postRef = _db.collection('posts').doc(postId);
    final likeRef = postRef.collection('likes').doc(uid);

    await _db.runTransaction((txn) async {
      final postSnap = await txn.get(postRef);
      final likeSnap = await txn.get(likeRef);

      final currentCount = (postSnap.data()?['likeCount'] ?? 0) as int;

      if (likeSnap.exists) {
        // Unlike
        txn.delete(likeRef);
        txn.update(postRef, {
          'likeCount': currentCount > 0 ? currentCount - 1 : 0,
        });
      } else {
        // Like
        txn.set(likeRef, {
          'uid': uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
        txn.update(postRef, {'likeCount': currentCount + 1});
      }
    });
  }
}
