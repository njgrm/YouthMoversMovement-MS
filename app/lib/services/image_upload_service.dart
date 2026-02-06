import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;

/// Service for handling image picking, compression, and uploading.
///
/// Images are compressed before upload to stay within Firebase free tier limits.
/// Target: ~50KB per image to allow ~20,000 member photos within 1GB.
class ImageUploadService {
  final FirebaseStorage _storage;
  final ImagePicker _picker;

  ImageUploadService({FirebaseStorage? storage, ImagePicker? picker})
    : _storage = storage ?? FirebaseStorage.instance,
      _picker = picker ?? ImagePicker();

  /// Maximum image dimension (width or height) after compression.
  static const int maxDimension = 400;

  /// Target quality for JPEG compression (0-100).
  static const int compressionQuality = 70;

  /// Maximum file size in bytes (~100KB).
  static const int maxFileSizeBytes = 100 * 1024;

  /// Pick an image from the gallery.
  Future<XFile?> pickFromGallery() async {
    try {
      return await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
    } catch (e) {
      throw Exception('Failed to pick image from gallery: $e');
    }
  }

  /// Pick an image from the camera.
  Future<XFile?> pickFromCamera() async {
    try {
      return await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
        preferredCameraDevice: CameraDevice.front,
      );
    } catch (e) {
      throw Exception('Failed to pick image from camera: $e');
    }
  }

  /// Compress an image file to reduce storage usage.
  ///
  /// Returns the compressed image as bytes.
  /// Targets ~50-100KB per image for efficient storage.
  Future<Uint8List?> compressImage(File file) async {
    try {
      // Get file extension
      final ext = path.extension(file.path).toLowerCase();

      // Compress based on format
      Uint8List? result;
      if (ext == '.png') {
        result = await FlutterImageCompress.compressWithFile(
          file.absolute.path,
          minWidth: maxDimension,
          minHeight: maxDimension,
          quality: compressionQuality,
          format: CompressFormat.png,
        );
      } else {
        // Default to JPEG for better compression
        result = await FlutterImageCompress.compressWithFile(
          file.absolute.path,
          minWidth: maxDimension,
          minHeight: maxDimension,
          quality: compressionQuality,
          format: CompressFormat.jpeg,
        );
      }

      // If still too large, compress more aggressively
      if (result != null && result.length > maxFileSizeBytes) {
        result = await FlutterImageCompress.compressWithList(
          result,
          minWidth: 300,
          minHeight: 300,
          quality: 50,
          format: CompressFormat.jpeg,
        );
      }

      return result;
    } catch (e) {
      throw Exception('Failed to compress image: $e');
    }
  }

  /// Compress an image from XFile (picked image).
  Future<Uint8List?> compressXFile(XFile xFile) async {
    return compressImage(File(xFile.path));
  }

  /// Upload a compressed image to Firebase Storage.
  ///
  /// Returns the download URL of the uploaded image.
  /// Path format: member_photos/{memberId}/{timestamp}.jpg
  Future<String> uploadMemberPhoto({
    required String memberId,
    required Uint8List imageBytes,
  }) async {
    try {
      // Create a unique filename with timestamp
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = '$timestamp.jpg';
      final storagePath = 'member_photos/$memberId/$fileName';

      // Create reference and upload
      final ref = _storage.ref().child(storagePath);
      final uploadTask = ref.putData(
        imageBytes,
        SettableMetadata(
          contentType: 'image/jpeg',
          customMetadata: {
            'memberId': memberId,
            'uploadedAt': DateTime.now().toIso8601String(),
          },
        ),
      );

      // Wait for upload to complete
      final snapshot = await uploadTask;

      // Get download URL
      final downloadUrl = await snapshot.ref.getDownloadURL();
      return downloadUrl;
    } catch (e) {
      throw Exception('Failed to upload image: $e');
    }
  }

  /// Delete an image from Firebase Storage by URL.
  Future<void> deleteImage(String imageUrl) async {
    try {
      final ref = _storage.refFromURL(imageUrl);
      await ref.delete();
    } catch (e) {
      // Ignore errors if image doesn't exist
      // This can happen if the image was already deleted
    }
  }

  /// Pick, compress, and upload an image in one operation.
  ///
  /// Returns the download URL or null if cancelled.
  Future<String?> pickCompressAndUpload({
    required String memberId,
    required ImageSource source,
  }) async {
    try {
      // Pick image
      final XFile? pickedFile;
      if (source == ImageSource.gallery) {
        pickedFile = await pickFromGallery();
      } else {
        pickedFile = await pickFromCamera();
      }

      if (pickedFile == null) return null;

      // Compress
      final compressedBytes = await compressXFile(pickedFile);
      if (compressedBytes == null) {
        throw Exception('Failed to compress image');
      }

      // Upload
      return await uploadMemberPhoto(
        memberId: memberId,
        imageBytes: compressedBytes,
      );
    } catch (e) {
      throw Exception('Failed to process image: $e');
    }
  }
}

/// Provider for the ImageUploadService.
final imageUploadServiceProvider = Provider<ImageUploadService>((ref) {
  return ImageUploadService();
});
