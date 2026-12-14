import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/services/donation_image_service.dart';

void main() {
  tearDown(() {
    DonationImageService.uploaderOverride = null;
  });

  final samplePng = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3]);
  final sampleJpg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 4, 5, 6]);
  final sampleWebp = Uint8List.fromList([
    0x52, 0x49, 0x46, 0x46, 0x00, 0x00, 0x00, 0x00,
    0x57, 0x45, 0x42, 0x50, 0x56, 0x50,
  ]);

  group('DonationImageService', () {
    test('يكشف صيغة الصورة الحقيقية ويبني مساراً ثابتاً يطابق سياسة Storage', () {
      expect(DonationImageService.detectFormat(samplePng), (ext: 'png', mime: 'image/png'));
      expect(DonationImageService.detectFormat(sampleJpg), (ext: 'jpg', mime: 'image/jpeg'));
      expect(DonationImageService.detectFormat(sampleWebp), (ext: 'webp', mime: 'image/webp'));

      final path = DonationImageService.objectPath('mosque-123', sampleJpg);
      expect(path, matches(RegExp(r'^mosque-123/qr-[0-9a-f]{12}\.jpg$')));
      // نفس الصورة تعيد المسار نفسه تماماً (لا تكرار في المخزن)
      expect(DonationImageService.objectPath('mosque-123', sampleJpg), path);
      // صورة مختلفة تعطي بصمة مختلفة فتكسر كاش CDN فوراً
      expect(DonationImageService.objectPath('mosque-123', samplePng), isNot(path));
    });

    test('resolveForSave يرفع الصورة الجديدة إلى Storage ويعيد رابط https قصيراً', () async {
      String? seenBucket;
      String? seenPath;
      String? seenMime;
      DonationImageService.uploaderOverride = ({
        required String bucket,
        required String path,
        required Uint8List bytes,
        required String contentType,
      }) async {
        seenBucket = bucket;
        seenPath = path;
        seenMime = contentType;
        return 'https://example.supabase.co/storage/v1/object/public/$bucket/$path';
      };

      final res = await DonationImageService.resolveForSave(
        mosqueId: 'm1',
        pickedBytes: samplePng,
      );

      expect(res.uploadedToCloud, isTrue);
      expect(res.usedOfflineFallback, isFalse);
      expect(res.tooLarge, isFalse);
      expect(seenBucket, 'donation_images');
      expect(seenMime, 'image/png');
      expect(seenPath, matches(RegExp(r'^m1/qr-[0-9a-f]{12}\.png$')));
      expect(res.url, startsWith('https://example.supabase.co/storage/v1/object/public/donation_images/m1/qr-'));
    });

    test('resolveForSave يحفظ data URI احتياطياً عند تعثّر الرفع بلا إنترنت', () async {
      DonationImageService.uploaderOverride = ({
        required String bucket,
        required String path,
        required Uint8List bytes,
        required String contentType,
      }) async =>
          throw Exception('offline');

      final res = await DonationImageService.resolveForSave(
        mosqueId: 'm1',
        pickedBytes: sampleJpg,
      );

      expect(res.uploadedToCloud, isFalse);
      expect(res.usedOfflineFallback, isTrue);
      expect(res.url, startsWith('data:image/jpeg;base64,'));
      expect(DonationImageService.decodeDataUri(res.url), sampleJpg);
    });

    test('resolveForSave يرقّي صورة base64 قديمة تلقائياً إلى Storage عند إعادة الحفظ', () async {
      DonationImageService.uploaderOverride = ({
        required String bucket,
        required String path,
        required Uint8List bytes,
        required String contentType,
      }) async =>
          'https://example.supabase.co/storage/v1/object/public/$bucket/$path';

      final legacyBase64 = DonationImageService.encodeDataUri(samplePng);
      final res = await DonationImageService.resolveForSave(
        mosqueId: 'm1',
        existingUrl: legacyBase64,
      );

      expect(res.uploadedToCloud, isTrue);
      expect(res.url, startsWith('https://example.supabase.co/storage/v1/object/public/donation_images/m1/qr-'));
    });

    test('resolveForSave يرفض الصور الأكبر من الحد الأقصى (512 KB)', () async {
      final huge = Uint8List(DonationImageService.maxUploadBytes + 1);
      final res = await DonationImageService.resolveForSave(
        mosqueId: 'm1',
        pickedBytes: huge,
      );
      expect(res.tooLarge, isTrue);
      expect(res.url, isNull);
    });

    test('resolveForSave يبقي رابط https القائم كما هو بلا رفع مكرر', () async {
      var calls = 0;
      DonationImageService.uploaderOverride = ({
        required String bucket,
        required String path,
        required Uint8List bytes,
        required String contentType,
      }) async {
        calls++;
        return 'https://ignored';
      };

      const existing = 'https://example.supabase.co/storage/v1/object/public/donation_images/m1/qr-0123456789ab.jpg';
      final res = await DonationImageService.resolveForSave(
        mosqueId: 'm1',
        existingUrl: existing,
      );

      expect(calls, 0);
      expect(res.uploadedToCloud, isFalse);
      expect(res.url, existing);
    });
  });
}
