import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'simple_crypto_service.dart';

class ChatService {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String get myUid => _auth.currentUser!.uid;

  String chatIdFor(String otherUid) {
    final ids = [myUid, otherUid]..sort();
    return "${ids[0]}_${ids[1]}";
  }

  Future<void> reactToMessage({
    required String otherUid,
    required String messageId,
    required String emoji,
  }) async {
    final chatId = chatIdFor(otherUid);
    final msgRef = _db
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .doc(messageId);

    await msgRef.set({
      'reactions': {myUid: emoji},
    }, SetOptions(merge: true));
  }

  Stream<QuerySnapshot> inboxStream() {
    return _db
        .collection('chats')
        .where('members', arrayContains: myUid)
        .snapshots();
  }

  Stream<QuerySnapshot> messagesStream(String chatId) {
    return _db
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Stream<DocumentSnapshot> chatDocStream(String chatId) {
    return _db.collection('chats').doc(chatId).snapshots();
  }

  Future<void> markSeen(String otherUid) async {
    final myUid = FirebaseAuth.instance.currentUser?.uid;
    if (myUid == null || otherUid.isEmpty) return;

    final chatId = chatIdFor(otherUid);
    final chatRef = FirebaseFirestore.instance.collection('chats').doc(chatId);

    await chatRef.set({
      'members': [myUid, otherUid], // IMPORTANT for create rule
      'updatedAt': FieldValue.serverTimestamp(),
      'seenAt': {myUid: FieldValue.serverTimestamp()},
    }, SetOptions(merge: true));
  }

  Future<void> sendText({
    required String otherUid,
    required String text,
  }) async {
    final msg = text.trim();
    if (msg.isEmpty) return;

    final chatId = chatIdFor(otherUid);
    final chatRef = _db.collection('chats').doc(chatId);
    final msgRef = chatRef.collection('messages').doc();

    final encrypted = SimpleCryptoService.instance.encryptText(msg);

    await chatRef.set({
      'members': [myUid, otherUid],
      'updatedAt': FieldValue.serverTimestamp(),
      'lastSenderId': myUid,
      'lastMessageType': 'text',
      'lastMessageEnc': encrypted,
      'lastMessageId': msgRef.id,
    }, SetOptions(merge: true));

    await msgRef.set({
      'senderId': myUid,
      'type': 'text',
      'encryptedText': encrypted,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> sendImage({
    required String otherUid,
    required String imageUrl,
  }) async {
    final chatId = chatIdFor(otherUid);
    final chatRef = _db.collection('chats').doc(chatId);
    final msgRef = chatRef.collection('messages').doc();

    await chatRef.set({
      'members': [myUid, otherUid],
      'updatedAt': FieldValue.serverTimestamp(),
      'lastSenderId': myUid,
      'lastMessageType': 'image',
      'lastImageUrl': imageUrl,
      'lastMessageId': msgRef.id,
    }, SetOptions(merge: true));

    await msgRef.set({
      'senderId': myUid,
      'type': 'image',
      'imageUrl': imageUrl,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteMessage({
    required String otherUid,
    required String messageId,
  }) async {
    final chatId = chatIdFor(otherUid);
    final chatRef = _db.collection('chats').doc(chatId);
    final msgRef = chatRef.collection('messages').doc(messageId);

    await msgRef.delete();


    final chatSnap = await chatRef.get();
    if (!chatSnap.exists) return;

    final data = chatSnap.data() as Map<String, dynamic>;
    final lastId = (data['lastMessageId'] ?? '').toString();
    if (lastId != messageId) return;

    final latest = await chatRef
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(1)
        .get();

    if (latest.docs.isEmpty) {
      // no messages left
      await chatRef.set({
        'lastMessageType': 'none',
        'lastMessageEnc': '',
        'lastImageUrl': '',
        'lastMessageId': '',
      }, SetOptions(merge: true));
      return;
    }

    final d = latest.docs.first;
    final m = d.data();
    final type = (m['type'] ?? 'text').toString();

    if (type == 'image') {
      await chatRef.set({
        'lastMessageType': 'image',
        'lastImageUrl': (m['imageUrl'] ?? '').toString(),
        'lastMessageEnc': '',
        'lastMessageId': d.id,
      }, SetOptions(merge: true));
    } else {
      await chatRef.set({
        'lastMessageType': 'text',
        'lastMessageEnc': (m['encryptedText'] ?? '').toString(),
        'lastImageUrl': '',
        'lastMessageId': d.id,
      }, SetOptions(merge: true));
    }
  }
}
