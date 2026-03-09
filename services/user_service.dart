import 'package:cloud_firestore/cloud_firestore.dart';

class UserService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> ensureUserProfile({
    required String uid,
    required String email,
  }) async {
    final ref = _db.collection('users').doc(uid);
    final snap = await ref.get();
    if (snap.exists) return;

    final usernameBase = email.split('@').first;

    await ref.set({
      'uid': uid,
      'email': email,
      'username': usernameBase,
      'displayName': usernameBase,
      'bio': '',
      'photoUrl': '',
      'createdAt': FieldValue.serverTimestamp(),
      'isNepalVerified': true,
    });
  }
}
