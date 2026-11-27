import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../models/profile_draft.dart';
import 'package:cached_network_image/cached_network_image.dart';

class Step3Photos extends StatefulWidget {
  final ProfileDraft draft;
  final ValueChanged<VoidCallback> onDraftUpdated;

  const Step3Photos({
    super.key,
    required this.draft,
    required this.onDraftUpdated,
  });

  @override
  State<Step3Photos> createState() => _Step3PhotosState();
}

class _Step3PhotosState extends State<Step3Photos> {
  final ImagePicker _picker = ImagePicker();
  int? _uploadingSlotIndex;

  void _addPhoto(BuildContext context, int slotIndex) {
    if (slotIndex >= 6 ||
        (slotIndex >= widget.draft.photos.length &&
            widget.draft.photos.length >= 6)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum 6 photos allowed.')),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD6CDC7),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Add Photo',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.lovyText,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ListTile(
                  leading: const Icon(
                    Icons.camera_alt_outlined,
                    color: AppColors.lovyOrange,
                  ),
                  title: const Text('Take photo'),
                  onTap: () {
                    Navigator.of(context).pop();
                    _pickAndUploadPhoto(slotIndex, ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_outlined,
                    color: AppColors.lovyOrange,
                  ),
                  title: const Text('Upload from gallery'),
                  onTap: () {
                    Navigator.of(context).pop();
                    _pickAndUploadPhoto(slotIndex, ImageSource.gallery);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickAndUploadPhoto(int slotIndex, ImageSource source) async {
    if (source == ImageSource.gallery) {
      final remaining = 6 - widget.draft.photos.length;
      List<XFile> pickedList = [];

      try {
        pickedList = await _picker.pickMultiImage(
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 85,
          limit: remaining > 0 ? remaining : 6,
        );
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not select photos: $error')),
          );
        }
        return;
      }

      if (pickedList.isEmpty || !mounted) return;

      setState(() => _uploadingSlotIndex = slotIndex);

      final failures = <String>[];

      for (final file in pickedList) {
        try {
          final response = await ApiClient().uploadPhoto(file);

          if (response.isSuccess && response.data != null) {
            final uploadedUrl = response.data!;

            widget.onDraftUpdated(() {
              if (widget.draft.photos.length < 6) {
                widget.draft.photos.add(uploadedUrl);
              }
            });
          } else {
            failures.add(
              '${file.name}: ${response.errorMessage ?? "Upload failed"}',
            );
          }
        } catch (error) {
          failures.add('${file.name}: $error');
        }
      }

      if (mounted) {
        setState(() => _uploadingSlotIndex = null);

        if (failures.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${failures.length} photo(s) failed. ${failures.first}',
              ),
            ),
          );
        }
      }

      return;
    }

    XFile? pickedFile;
    try {
      pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
    } catch (_) {
      pickedFile = null;
    }

    if (pickedFile == null) {
      return;
    }

    setState(() => _uploadingSlotIndex = slotIndex);

    String? finalUrl;
    String? uploadError;
    try {
      final response = await ApiClient().uploadPhoto(pickedFile);
      if (response.isSuccess && response.data != null) {
        finalUrl = response.data!;
      } else {
        uploadError = response.errorMessage;
      }
    } catch (error) {
      uploadError = error.toString();
    }

    if (finalUrl == null) {
      if (mounted) {
        setState(() => _uploadingSlotIndex = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uploadError ?? 'Photo upload failed. Please try again.',
            ),
          ),
        );
      }
      return;
    }
    final uploadedUrl = finalUrl;

    widget.onDraftUpdated(() {
      if (slotIndex < widget.draft.photos.length) {
        widget.draft.photos[slotIndex] = uploadedUrl;
      } else if (widget.draft.photos.length < 6) {
        widget.draft.photos.add(uploadedUrl);
      }
    });

    if (mounted) {
      setState(() => _uploadingSlotIndex = null);
    }
  }

  void _removePhoto(int index) {
    widget.onDraftUpdated(() {
      if (index < widget.draft.photos.length) {
        widget.draft.photos.removeAt(index);
      }
    });
  }

  void _setAsPrimary(int index) {
    if (index == 0 || index >= widget.draft.photos.length) return;
    widget.onDraftUpdated(() {
      final photo = widget.draft.photos.removeAt(index);
      widget.draft.photos.insert(0, photo);
    });
  }

  Widget _buildImageWidget(String photoUrl) {
    final resolvedUrl = ApiConfig.resolveImageUrl(photoUrl);
    if (resolvedUrl.startsWith('http://') ||
        resolvedUrl.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: resolvedUrl,
        fit: BoxFit.cover,
        memCacheWidth: 600,
        fadeInDuration: const Duration(milliseconds: 150),
        placeholder: (ctx, url) => Container(
          color: const Color(0xFFF3EDE8),
          child: const Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.lovyOrange),
              ),
            ),
          ),
        ),
        errorWidget: (ctx, url, error) => Container(
          color: const Color(0xFFF3EDE8),
          child: const Center(
            child: Icon(
              Icons.broken_image_outlined,
              color: AppColors.lovyMuted,
            ),
          ),
        ),
      );
    }

    if (!kIsWeb && File(photoUrl).existsSync()) {
      return Image.file(
        File(photoUrl),
        fit: BoxFit.cover,
        errorBuilder: (ctx, err, stack) => Container(
          color: const Color(0xFFF3EDE8),
          child: const Center(
            child: Icon(
              Icons.broken_image_outlined,
              color: AppColors.lovyMuted,
            ),
          ),
        ),
      );
    }

    return Image.asset(
      photoUrl,
      fit: BoxFit.cover,
      errorBuilder: (ctx, err, stack) => Container(
        color: const Color(0xFFF3EDE8),
        child: const Center(
          child: Icon(Icons.broken_image_outlined, color: AppColors.lovyMuted),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: AppSpacing.md),
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: GoogleFonts.fredoka(
                fontSize: 32,
                fontWeight: FontWeight.w700,
                color: AppColors.lovyText,
                height: 1.15,
              ),
              children: const [
                TextSpan(text: 'Show us your\n'),
                TextSpan(
                  text: 'best side',
                  style: TextStyle(color: AppColors.lovyOrange),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Add photos that show the real you.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.lovyMuted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: _buildPhotoSlot(
                  context,
                  index: 0,
                  height: 240,
                  isMainHero: true,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 1,
                child: SizedBox(
                  height: 240,
                  child: Column(
                    children: [
                      Expanded(
                        child: _buildPhotoSlot(
                          context,
                          index: 1,
                          height: double.infinity,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: _buildPhotoSlot(
                          context,
                          index: 2,
                          height: double.infinity,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildPhotoSlot(context, index: 3, height: 110)),
              const SizedBox(width: 12),
              Expanded(child: _buildPhotoSlot(context, index: 4, height: 110)),
              const SizedBox(width: 12),
              Expanded(child: _buildPhotoSlot(context, index: 5, height: 110)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: widget.draft.photos.length >= 2
                  ? const Color(0xFFE8F5E9)
                  : const Color(0xFFFFF0E6),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  widget.draft.photos.length >= 2
                      ? Icons.check_circle_rounded
                      : Icons.info_outline_rounded,
                  size: 16,
                  color: widget.draft.photos.length >= 2
                      ? const Color(0xFF2E7D32)
                      : AppColors.lovyOrange,
                ),
                const SizedBox(width: 6),
                Text(
                  '2 photos minimum (${widget.draft.photos.length}/6 added)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: widget.draft.photos.length >= 2
                        ? const Color(0xFF2E7D32)
                        : AppColors.lovyOrange,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }

  Widget _buildPhotoSlot(
    BuildContext context, {
    required int index,
    required double height,
    bool isMainHero = false,
  }) {
    final bool isUploading = _uploadingSlotIndex == index;
    final bool hasPhoto = index < widget.draft.photos.length;
    final bool isMain = index == 0 && hasPhoto;

    if (isUploading) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: const Color(0xFFFBF6F2),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.lovyOrange, width: 1.5),
        ),
        child: const Center(
          child: SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.lovyOrange),
            ),
          ),
        ),
      );
    }

    if (hasPhoto) {
      final photoUrl = widget.draft.photos[index];

      return Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isMain ? AppColors.lovyOrange : AppColors.lovyBorder,
            width: isMain ? 2.2 : 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: isMain
                  ? AppColors.lovyOrange.withValues(alpha: 0.18)
                  : Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildImageWidget(photoUrl),
              if (isMain)
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      gradient: AppColors.lovyGradient,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 5,
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.star_rounded, color: Colors.white, size: 12),
                        SizedBox(width: 3),
                        Text(
                          'MAIN PHOTO',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Positioned(
                top: 6,
                right: 6,
                child: GestureDetector(
                  onTap: () => _removePhoto(index),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              if (!isMain)
                Positioned(
                  bottom: 6,
                  right: 6,
                  child: GestureDetector(
                    onTap: () => _setAsPrimary(index),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Main',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.lovyText,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return Semantics(
      label: index == 0 ? 'Add main photo' : 'Add photo $index',
      button: true,
      child: InkWell(
        onTap: () => _addPhoto(context, index),
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              height: height,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFFBF6F2),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isMainHero
                      ? AppColors.lovyOrange.withValues(alpha: 0.45)
                      : const Color(0xFFEADBCE),
                  width: isMainHero ? 1.6 : 1.2,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Center(
                  child: Icon(
                    Icons.person_rounded,
                    size: isMainHero ? 130 : 64,
                    color: const Color(0xFFEFE5DC),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -6,
              right: -6,
              child: Container(
                width: isMainHero ? 34 : 26,
                height: isMainHero ? 34 : 26,
                decoration: BoxDecoration(
                  gradient: AppColors.lovyGradient,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.lovyOrange.withValues(alpha: 0.4),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.add_rounded,
                  color: Colors.white,
                  size: isMainHero ? 20 : 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
