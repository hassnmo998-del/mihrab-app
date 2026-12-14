import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// نتيجة تجهيز صورة باركود التبرع للحفظ السحابي.
@immutable
class DonationImageSaveResult {
  /// الرابط النهائي الذي يُحفظ في `mosques.donation_image_url` (رابط Storage
  /// قصير، أو data URI احتياطي فقط إن تعذّر الرفع بلا إنترنت، أو null عند الإزالة).
  final String? url;

  /// هل رُفعت الصورة فعلاً إلى Supabase Storage في هذه العملية؟
  final bool uploadedToCloud;

  /// هل اضطررنا للاحتفاظ مؤقتاً بـ data URI لعدم توفر اتصال أو عدم إنشاء المخزن بعد؟
  final bool usedOfflineFallback;

  /// هل تجاوزت الصورة المختارة الحد الأقصى المسموح به؟
  final bool tooLarge;

  const DonationImageSaveResult({
    required this.url,
    this.uploadedToCloud = false,
    this.usedOfflineFallback = false,
    this.tooLarge = false,
  });
}

typedef DonationImageUploader = Future<String> Function({
  required String bucket,
  required String path,
  required Uint8List bytes,
  required String contentType,
});

/// رفع صور باركود التبرع (شام كاش وغيرها) إلى Supabase Storage بدل تخزينها
/// كنص base64 ضخم داخل جدولي `mosques` و `community_events`.
///
/// - اسم الملف يحمل بصمة المحتوى (`<mosqueId>/qr-<sha256_12>.<ext>`) فلا يتكرر
///   الملف في التخزين، ويتبدّل الرابط فوراً عند تغيير الصورة بلا كاش قديم.
/// - صالح تماماً للويب (`kIsWeb`) بلا أي اعتماد على `dart:io`.
class DonationImageService {
  DonationImageService._();

  static const String bucketName = 'donation_images';

  /// مطابق لـ `file_size_limit` في `supabase/migrations/donation_images_storage.sql`.
  static const int maxUploadBytes = 512 * 1024;

  /// سقف احتياطي عند الحفظ بلا إنترنت حتى لا يتضخم صف قاعدة البيانات بصورة عملاقة.
  static const int maxFallbackDataUriBytes = 200 * 1024;

  @visibleForTesting
  static DonationImageUploader? uploaderOverride;

  /// يكشف نوع الصورة الحقيقي من الترويسة الثنائية (Magic Bytes).
  static ({String ext, String mime}) detectFormat(Uint8List bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return (ext: 'png', mime: 'image/png');
    }
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return (ext: 'jpg', mime: 'image/jpeg');
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 && // R
        bytes[1] == 0x49 && // I
        bytes[2] == 0x46 && // F
        bytes[3] == 0x46 && // F
        bytes[8] == 0x57 && // W
        bytes[9] == 0x45 && // E
        bytes[10] == 0x42 && // B
        bytes[11] == 0x50) {
      // P
      return (ext: 'webp', mime: 'image/webp');
    }
    return (ext: 'jpg', mime: 'image/jpeg');
  }

  /// المسار الثابت داخل مخزن `donation_images`: `<mosqueId>/qr-<hash12>.<ext>`.
  static String objectPath(String mosqueId, Uint8List bytes) {
    final cleanId = mosqueId.trim().replaceAll('/', '');
    final hash12 = sha256.convert(bytes).toString().substring(0, 12);
    final fmt = detectFormat(bytes);
    return '$cleanId/qr-$hash12.${fmt.ext}';
  }

  static bool isDataUri(String? value) =>
      value != null && value.trimLeft().startsWith('data:image');

  static bool isNetworkUrl(String? value) =>
      value != null &&
      (value.startsWith('http://') || value.startsWith('https://'));

  static Uint8List? decodeDataUri(String? value) {
    if (!isDataUri(value)) return null;
    try {
      final raw = value!.trim();
      final comma = raw.indexOf(',');
      final payload = comma == -1 ? raw : raw.substring(comma + 1);
      final bytes = base64Decode(payload);
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    }
  }

  static String encodeDataUri(Uint8List bytes) {
    final fmt = detectFormat(bytes);
    return 'data:${fmt.mime};base64,${base64Encode(bytes)}';
  }

  /// يرفع الصورة إلى Supabase Storage ويعيد رابطها العام، أو `null` عند التعثّر.
  static Future<String?> uploadBytes({
    required String mosqueId,
    required Uint8List bytes,
  }) async {
    final cleanId = mosqueId.trim();
    if (cleanId.isEmpty || bytes.isEmpty || bytes.length > maxUploadBytes) {
      return null;
    }
    final fmt = detectFormat(bytes);
    final path = objectPath(cleanId, bytes);
    try {
      final uploader = uploaderOverride ?? _uploadToSupabaseStorage;
      final url = await uploader(
        bucket: bucketName,
        path: path,
        bytes: bytes,
        contentType: fmt.mime,
      );
      return url.trim().isEmpty ? null : url.trim();
    } catch (e) {
      debugPrint('⚠️ [DonationImageService] upload failed ($path): $e');
      return null;
    }
  }

  /// يجهّز قيمة `donation_image_url` عند حفظ إعدادات التبرع:
  /// - صورة جديدة مختارة: تُرفع إلى Storage، وإن تعذّر الاتصال يُحفظ data URI احتياطي
  ///   بشرط ألا يتجاوز 200 KB حتى لا يضيع عمل المدير.
  /// - صورة قديمة مخزّنة بـ base64: تُرقّى تلقائياً إلى Storage عند الحفظ متى توفر الاتصال.
  /// - رابط https جاهز أو فارغ (إزالة الصورة): يُعاد كما هو بلا طلب إضافي.
  static Future<DonationImageSaveResult> resolveForSave({
    required String mosqueId,
    Uint8List? pickedBytes,
    String? existingUrl,
  }) async {
    if (pickedBytes != null && pickedBytes.isNotEmpty) {
      if (pickedBytes.length > maxUploadBytes) {
        return const DonationImageSaveResult(url: null, tooLarge: true);
      }
      final uploaded = await uploadBytes(mosqueId: mosqueId, bytes: pickedBytes);
      if (uploaded != null) {
        return DonationImageSaveResult(url: uploaded, uploadedToCloud: true);
      }
      if (pickedBytes.length <= maxFallbackDataUriBytes) {
        return DonationImageSaveResult(
          url: encodeDataUri(pickedBytes),
          usedOfflineFallback: true,
        );
      }
      return const DonationImageSaveResult(url: null, tooLarge: true);
    }

    final cleanExisting = existingUrl?.trim();
    if (cleanExisting == null || cleanExisting.isEmpty) {
      return const DonationImageSaveResult(url: null);
    }

    if (isDataUri(cleanExisting)) {
      final decoded = decodeDataUri(cleanExisting);
      if (decoded != null && decoded.length <= maxUploadBytes) {
        final uploaded = await uploadBytes(mosqueId: mosqueId, bytes: decoded);
        if (uploaded != null) {
          return DonationImageSaveResult(url: uploaded, uploadedToCloud: true);
        }
      }
      return DonationImageSaveResult(url: cleanExisting);
    }

    return DonationImageSaveResult(url: cleanExisting);
  }

  static Future<String> _uploadToSupabaseStorage({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final client = Supabase.instance.client;
    await client.storage
        .from(bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: contentType,
            cacheControl: '31536000',
            upsert: true,
          ),
        )
        .timeout(const Duration(seconds: 20));
    return client.storage.from(bucket).getPublicUrl(path);
  }
}
