import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FollowService {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String? get _uid => _auth.currentUser?.uid;

  Stream<bool> isFollowingStream(String targetUid) {
    final uid = _uid;
    if (uid == null) return const Stream<bool>.empty();

    return _db
        .collection('users')
        .doc(uid)
        .collection('following')
        .doc(targetUid)
        .snapshots()
        .map((doc) => doc.exists);
  }

  Stream<int> followersCountStream(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('followers')
        .snapshots()
        .map((s) => s.docs.length);
  }

  Stream<int> followingCountStream(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('following')
        .snapshots()
        .map((s) => s.docs.length);
  }

  Future<void> follow(String targetUid) async {
    final uid = _uid;
    if (uid == null) return;
    if (uid == targetUid) return; 

    final myFollowingRef = _db
        .collection('users')
        .doc(uid)
        .collection('following')
        .doc(targetUid);

    final theirFollowersRef = _db
        .collection('users')
        .doc(targetUid)
        .collection('followers')
        .doc(uid);

    await _db.runTransaction((txn) async {
      final already = await txn.get(myFollowingRef);
      if (already.exists) return;

      txn.set(myFollowingRef, {'createdAt': FieldValue.serverTimestamp()});

      txn.set(theirFollowersRef, {'createdAt': FieldValue.serverTimestamp()});
    });
  }

  Future<void> unfollow(String targetUid) async {
    final uid = _uid;
    if (uid == null) return;
    if (uid == targetUid) return;

    final myFollowingRef = _db
        .collection('users')
        .doc(uid)
        .collection('following')
        .doc(targetUid);

    final theirFollowersRef = _db
        .collection('users')
        .doc(targetUid)
        .collection('followers')
        .doc(uid);

    await _db.runTransaction((txn) async {
      txn.delete(myFollowingRef);
      txn.delete(theirFollowersRef);
    });
  }
}
