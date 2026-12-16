import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class MediaService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  String _getContentType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.mp4')) return 'video/mp4';
    return 'image/jpeg';
  }

  Future<String?> uploadChatMedia(String conversationId, XFile file) async {
    try {
      final String fileName =
          '${DateTime.now().millisecondsSinceEpoch}_${file.name}';
      final Reference ref = _storage.ref().child(
        'chats/$conversationId/$fileName',
      );

      final UploadTask uploadTask = ref.putFile(
        File(file.path),
        SettableMetadata(contentType: _getContentType(file.name)),
      );
      final TaskSnapshot snapshot = await uploadTask.whenComplete(() {});
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      return null;
    }
  }

  Future<String?> uploadChatVideo(String conversationId, XFile file) async {
    try {
      final String fileName =
          '${DateTime.now().millisecondsSinceEpoch}_${file.name}';
      final Reference ref = _storage.ref().child(
        'chats/$conversationId/videos/$fileName',
      );

      final UploadTask uploadTask = ref.putFile(
        File(file.path),
        SettableMetadata(contentType: 'video/mp4'),
      );
      final TaskSnapshot snapshot = await uploadTask.whenComplete(() {});
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      return null;
    }
  }

  Future<String?> uploadCommentMedia(String postId, XFile file) async {
    try {
      final String fileName =
          '${DateTime.now().millisecondsSinceEpoch}_${file.name}';
      final Reference ref = _storage.ref().child('comments/$postId/$fileName');

      final UploadTask uploadTask = ref.putFile(
        File(file.path),
        SettableMetadata(contentType: _getContentType(file.name)),
      );
      final TaskSnapshot snapshot = await uploadTask.whenComplete(() {});
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      return null;
    }
  }
}
