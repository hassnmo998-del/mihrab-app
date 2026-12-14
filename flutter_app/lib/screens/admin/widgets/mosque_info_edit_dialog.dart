import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import 'admin_glass_sheets.dart';

/// تعديل معلومات المسجد التي أُدخلت عند تسجيله: الاسم، المدينة، العنوان،
/// الهاتف، والموقع. كود الإدارة والفرع (رجال/نساء) لا يتغيّران من هنا.
class MosqueInfoEditDialog extends StatefulWidget {
  final Mosque mosque;

  const MosqueInfoEditDialog({super.key, required this.mosque});

  static Future<void> show(BuildContext context, Mosque mosque) =>
      showMihrabGlassSheet<void>(
        context: context,
        builder: (_) => MosqueInfoEditDialog(mosque: mosque),
      );

  @override
  State<MosqueInfoEditDialog> createState() => _MosqueInfoEditDialogState();
}

class _MosqueInfoEditDialogState extends State<MosqueInfoEditDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _phoneCtrl;

  Position? _newPosition;
  bool _isLocating = false;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final m = widget.mosque;
    _nameCtrl = TextEditingController(text: m.name);
    _cityCtrl = TextEditingController(text: m.city);
    _addressCtrl = TextEditingController(text: m.address ?? '');
    _phoneCtrl = TextEditingController(text: m.phone ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _cityCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _captureLocation() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isLocating = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        final pos = await Geolocator.getCurrentPosition();
        if (!mounted) return;
        setState(() => _newPosition = pos);
      } else {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('يرجى السماح بالوصول للموقع لتحديث مكان المسجد'),
          ),
        );
      }
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('تعذّر تحديد الموقع الآن')),
      );
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'اسم المسجد مطلوب');
      return;
    }
    final city = _cityCtrl.text.trim();

    context.read<DataService>().updateMosque(
          id: widget.mosque.id,
          name: name,
          // المدينة لا تُترك فارغة: تُعرض بجانب اسم المسجد في كل القوائم
          city: city.isEmpty ? widget.mosque.city : city,
          address: _addressCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          latitude: _newPosition?.latitude,
          longitude: _newPosition?.longitude,
        );

    final messenger = ScaffoldMessenger.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: const Text('تم حفظ معلومات المسجد'),
        backgroundColor: primary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final located = _newPosition != null;
    final locationAccent = located ? AppColors.emeraldSuccess : primary;

    return MihrabGlassSheetContainer(
      title: 'تعديل معلومات المسجد',
      icon: Icons.edit_location_alt_outlined,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _nameCtrl,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'اسم المسجد *',
              prefixIcon: Icons.mosque_outlined,
              errorText: _nameError,
            ),
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _cityCtrl,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'المدينة / المحافظة',
              prefixIcon: Icons.location_city_outlined,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _addressCtrl,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'الحي / العنوان التفصيلي',
              prefixIcon: Icons.map_outlined,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'هاتف التواصل مع إدارة المسجد',
              prefixIcon: Icons.phone_outlined,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _isLocating ? null : _captureLocation,
            icon: _isLocating
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: locationAccent,
                    ),
                  )
                : Icon(
                    located
                        ? Icons.check_circle_outline_rounded
                        : Icons.my_location_rounded,
                    color: locationAccent,
                    size: 18,
                  ),
            label: Text(
              located
                  ? 'سيُحفظ موقعك الحالي موقعاً للمسجد'
                  : 'تحديث موقع المسجد إلى موقعي الحالي',
              style: AppTypography.font(
                color: locationAccent,
                fontSize: 12.8,
                fontWeight: FontWeight.w800,
              ),
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
              side: BorderSide(color: locationAccent.withValues(alpha: 0.55)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            located
                ? 'اضغط «حفظ» لاعتماد الموقع الجديد.'
                : 'الموقع الحالي يبقى كما هو ما لم تضغط الزر وأنت داخل المسجد.',
            style: AppTypography.font(
              fontSize: 11.5,
              height: 1.45,
              color: textSecondary,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'إلغاء',
            style: AppTypography.font(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: textSecondary,
            ),
          ),
        ),
        ElevatedButton.icon(
          onPressed: _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          ),
          icon: const Icon(Icons.check_rounded, size: 17),
          label: Text(
            'حفظ',
            style: AppTypography.font(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}
