import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_config.dart';
import '../../../world/data/world_socket_service.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/image_viewer_screen.dart';
import '../../../../core/widgets/lovy_primary_button.dart';
import '../../../auth/auth_routes.dart';
import '../../data/profile_repository.dart';
import '../../models/user_profile.dart';
import '../../../compatibility/data/compatibility_repository.dart';
import '../../../compatibility/presentation/screens/compatibility_questionnaire_screen.dart';
import 'blocked_accounts_screen.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../stories/data/stories_repository.dart';
import '../../../stories/models/story.dart';
import '../../../stories/presentation/screens/story_viewer_screen.dart';

class ProfileScreen extends StatefulWidget {
  final ProfileRepository? profileRepository;
  final bool isEmbedded;
  final Function(int)? onTabSelected;

  const ProfileScreen({
    super.key,
    this.profileRepository,
    this.isEmbedded = false,
    this.onTabSelected,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final ProfileRepository _profileRepo;
  final StoriesRepository _storiesRepo = StoriesRepository();
  List<StoryUser> _storyUsers = [];
  final ImagePicker _picker = ImagePicker();
  UserProfile _profile = const UserProfile(id: '', displayName: '', age: 0);
  bool _isLoading = true;
  bool _isUploadingPhoto = false;
  bool _isCompatibilityComplete = false;
  bool _isCompatibilityLoading = true;
  final CompatibilityRepository _compatibilityRepository =
      CompatibilityRepository();

  @override
  void initState() {
    super.initState();
    _profileRepo = widget.profileRepository ?? ProfileRepository();
    _loadProfile();
    _loadCompatibilityStatus();
    _loadProfileStories();
  }

  StoryUser? get _myStoryUser {
    final userId = _profile.userId;
    for (final user in _storyUsers) {
      if (user.userId == userId) return user;
    }
    return null;
  }

  Future<void> _loadProfileStories() async {
    try {
      final users = await _storiesRepo.fetchStories();
      if (!mounted) return;
      setState(() => _storyUsers = users);
    } catch (_) {}
  }

  Future<void> _openMyStory() async {
    final users = _storyUsers;
    final userId = _profile.userId.isNotEmpty
        ? _profile.userId
        : ApiClient().currentUserId ?? '';
    final index = users.indexWhere((user) => user.userId == userId);
    if (index < 0 || userId.isEmpty) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => StoryViewerScreen(
          storyUsers: users,
          initialUserIndex: index,
          currentUserId: userId,
          repository: _storiesRepo,
        ),
      ),
    );
    if (mounted) await _loadProfileStories();
  }

  Future<void> _loadProfile() async {
    final cached = await _profileRepo.getCachedProfile();
    if (cached != null && mounted) {
      setState(() {
        _profile = cached;
        _isLoading = false;
      });
    }

    final prof = await _profileRepo.fetchMyProfile();
    if (mounted) {
      setState(() {
        if (prof != null) {
          _profile = prof;
          ApiClient().saveAccountProfile(
            userId: prof.userId,
            email: ApiClient().currentUserEmail ?? '',
            displayName: prof.displayName,
            avatarUrl: prof.avatarUrl,
          );
        }
        _isLoading = false;
      });
    }
  }

  Future<void> _loadCompatibilityStatus() async {
    try {
      final result = await _compatibilityRepository.getMyAnswers();
      if (!mounted) return;

      setState(() {
        _isCompatibilityComplete = result.isComplete;
        _isCompatibilityLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isCompatibilityLoading = false);
    }
  }

  Future<void> _openCompatibilityQuestionnaire() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const CompatibilityQuestionnaireScreen(),
      ),
    );

    if (result == true) {
      await _loadCompatibilityStatus();
    }
  }

  Widget _buildCompatibilitySection() {
    final isComplete = _isCompatibilityComplete;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.lovyBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.lovyOrange.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.favorite_rounded,
                  color: AppColors.lovyOrange,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isComplete ? 'Your Preferences Are Set!' : 'Get to Know Me',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.lovyText,
                  ),
                ),
              ),
              if (isComplete)
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.lovyOrange,
                  size: 21,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            isComplete
                ? 'Your compatibility preferences are complete. You can update them anytime.'
                : 'Share a little more about your personality and what matters to you in a connection.',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              height: 1.5,
              color: AppColors.lovyMuted,
            ),
          ),
          const SizedBox(height: 16),
          LovyPrimaryButton(
            text: isComplete
                ? 'Edit Your Preferences'
                : 'Set Up Your Preferences',
            icon: Icons.arrow_forward_rounded,
            onPressed: _isCompatibilityLoading
                ? null
                : _openCompatibilityQuestionnaire,
          ),
        ],
      ),
    );
  }

  Future<void> _pickAndAddPhoto(ImageSource source) async {
    if (_profile.photos.length >= 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Maximum 6 photos allowed. Please remove a photo first.',
          ),
        ),
      );
      return;
    }

    if (source == ImageSource.gallery) {
      final remaining = 6 - _profile.photos.length;
      List<XFile> pickedList = [];
      try {
        pickedList = await _picker.pickMultiImage(
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 85,
          limit: remaining > 0 ? remaining : 6,
        );
      } catch (_) {}

      if (pickedList.isEmpty) return;

      setState(() => _isUploadingPhoto = true);

      final newUrls = <String>[];
      for (final file in pickedList.take(remaining)) {
        try {
          final res = await ApiClient().uploadPhoto(file);
          if (res.isSuccess && res.data != null) {
            newUrls.add(res.data!);
          }
        } catch (_) {}
      }

      if (newUrls.isNotEmpty) {
        final updatedPhotos = List<String>.from(_profile.photos)
          ..addAll(newUrls);
        final saved = await _profileRepo.updateMyProfile({
          'photos': updatedPhotos,
        });
        if (mounted) {
          setState(() {
            if (saved) {
              _profile = _profile.copyWith(photos: updatedPhotos);
            }
            _isUploadingPhoto = false;
          });
        }
      } else {
        if (mounted) setState(() => _isUploadingPhoto = false);
      }
      return;
    }

    XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
    } catch (_) {
      picked = null;
    }

    if (picked == null) return;

    setState(() => _isUploadingPhoto = true);

    String? finalUrl;
    String? uploadError;
    try {
      final res = await ApiClient().uploadPhoto(picked);
      if (res.isSuccess && res.data != null) {
        finalUrl = res.data!;
      } else {
        uploadError = res.errorMessage;
      }
    } catch (error) {
      uploadError = error.toString();
    }

    if (finalUrl == null) {
      if (mounted) {
        setState(() => _isUploadingPhoto = false);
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

    if (_profile.photos.length >= 6) {
      if (mounted) setState(() => _isUploadingPhoto = false);
      return;
    }

    final updatedPhotos = List<String>.from(_profile.photos)..add(finalUrl);
    final saved = await _profileRepo.updateMyProfile({'photos': updatedPhotos});

    if (mounted) {
      setState(() {
        if (saved) {
          _profile = _profile.copyWith(photos: updatedPhotos);
        }
        _isUploadingPhoto = false;
      });
      if (!saved) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Photo uploaded, but the profile update failed.'),
          ),
        );
      }
    }
  }

  Future<void> _deletePhoto(int index) async {
    if (index < 0 || index >= _profile.photos.length) return;

    // Ensure at least 2 profile photos remain.
    if (_profile.photos.length <= 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('At least 2 photos are required on your profile.'),
        ),
      );
      return;
    }

    final updated = List<String>.from(_profile.photos)..removeAt(index);

    final saved = await _profileRepo.updateMyProfile({'photos': updated});

    if (saved && mounted) {
      setState(() {
        _profile = _profile.copyWith(photos: updated);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Photo removed successfully.')),
      );
    }
  }

  void _showAddPhotoSheet() {
    if (_profile.photos.length >= 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Maximum 6 photos allowed. Remove a photo to add a new one.',
          ),
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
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
                  'Add Photo (${_profile.photos.length}/6)',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.lovyText,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ListTile(
                  leading: const Icon(
                    Icons.camera_alt_outlined,
                    color: Color(0xFFFF6A2A),
                  ),
                  title: const Text('Take photo'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _pickAndAddPhoto(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_outlined,
                    color: Color(0xFFFF6A2A),
                  ),
                  title: const Text('Upload from gallery'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _pickAndAddPhoto(ImageSource.gallery);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showEditMainPhotoSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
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
                  'Change Main Profile Photo',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.lovyText,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ListTile(
                  leading: const Icon(
                    Icons.camera_alt_outlined,
                    color: Color(0xFFFF6A2A),
                  ),
                  title: const Text('Take photo'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _pickAndEditMainPhoto(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_outlined,
                    color: Color(0xFFFF6A2A),
                  ),
                  title: const Text('Choose from gallery'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _pickAndEditMainPhoto(ImageSource.gallery);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickAndEditMainPhoto(ImageSource source) async {
    XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
    } catch (_) {
      picked = null;
    }

    if (picked == null) return;

    setState(() => _isUploadingPhoto = true);

    String? finalUrl;
    String? uploadError;
    try {
      final res = await ApiClient().uploadPhoto(picked);
      if (res.isSuccess && res.data != null) {
        finalUrl = res.data!;
      } else {
        uploadError = res.errorMessage;
      }
    } catch (error) {
      uploadError = error.toString();
    }

    if (finalUrl == null) {
      if (mounted) {
        setState(() => _isUploadingPhoto = false);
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

    final updatedPhotos = List<String>.from(_profile.photos);
    if (updatedPhotos.isNotEmpty) {
      updatedPhotos[0] = finalUrl;
    } else {
      updatedPhotos.add(finalUrl);
    }

    final saved = await _profileRepo.updateMyProfile({'photos': updatedPhotos});

    if (mounted) {
      setState(() {
        if (saved) {
          _profile = _profile.copyWith(photos: updatedPhotos);
        }
        _isUploadingPhoto = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved
                ? 'Main profile photo updated successfully!'
                : 'Failed to update profile photo.',
          ),
        ),
      );
    }
  }

  void _openEditInterestsSheet() {
    final availableInterests = [
      'Coffee',
      'Dogs',
      'Music',
      'Cats',
      'Gaming',
      'Travel',
      'Hiking',
      'Fitness',
      'Running',
      'Cycling',
      'Nature',
      'Football',
      'Cricket',
      'Photography',
      'Movies',
      'Cooking',
      'Reading',
      'Technology',
      'Art',
      'Design',
      'Dancing',
      'Writing',
      'Yoga',
      'Foodie',
      'Fashion',
      'Anime',
    ];

    List<String> selected = List<String>.from(_profile.interests);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          return Material(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.lg,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD6CDC7),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Edit Interests',
                          style: GoogleFonts.fredoka(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.lovyText,
                          ),
                        ),
                        Text(
                          '${selected.length}/8',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: selected.length >= 3
                                ? const Color(0xFFFF6A2A)
                                : Colors.grey,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Select between 3 and 8 interests to find matching vibes.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        color: AppColors.lovyMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.of(context).size.height * 0.5,
                      ),
                      child: SingleChildScrollView(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 10,
                          children: availableInterests.map((interest) {
                            final isSelected = selected.contains(interest);
                            final icon = _getInterestIcon(interest);
                            return FilterChip(
                              avatar: Icon(
                                icon,
                                size: 16,
                                color: isSelected
                                    ? const Color(0xFFFF6A2A)
                                    : const Color(0xFF757575),
                              ),
                              label: Text(interest),
                              selected: isSelected,
                              onSelected: (bool sel) {
                                setSheetState(() {
                                  if (sel) {
                                    if (selected.length < 8) {
                                      selected.add(interest);
                                    } else {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Maximum 8 interests allowed.',
                                          ),
                                        ),
                                      );
                                    }
                                  } else {
                                    selected.remove(interest);
                                  }
                                });
                              },
                              selectedColor: const Color(0xFFFFEADB),
                              backgroundColor: const Color(0xFFFBF6F2),
                              labelStyle: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected
                                    ? const Color(0xFFFF6A2A)
                                    : AppColors.lovyText,
                              ),
                              side: BorderSide(
                                color: isSelected
                                    ? const Color(0xFFFF6A2A)
                                    : const Color(0xFFEADBCE),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    LovyPrimaryButton(
                      text: 'Save Interests',
                      onPressed: selected.length < 3
                          ? null
                          : () async {
                              Navigator.of(ctx).pop();
                              setState(() {
                                _profile = _profile.copyWith(
                                  interests: selected,
                                );
                              });
                              await _profileRepo.updateMyProfile({
                                'interests': selected,
                              });
                              if (mounted) {
                                _loadProfile();
                                _loadCompatibilityStatus();
                                _loadProfileStories();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Interests updated successfully!',
                                    ),
                                  ),
                                );
                              }
                            },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _openEditProfileSheet() {
    final bioController = TextEditingController(text: _profile.bio);
    final cityController = TextEditingController(text: _profile.city);
    final occupationController = TextEditingController(
      text: _profile.occupation,
    );
    int editFeet = _profile.heightFeet > 0 ? _profile.heightFeet : 5;
    int editInches = _profile.heightInches;
    bool hasHeight = _profile.heightCm > 0;
    String editSmoking = _profile.smoking;
    String editDrinking = _profile.drinking;
    bool isLocating = false;

    final smokingOptions = const [
      'Non-smoker',
      'Social smoker',
      'Regular smoker',
      'Trying to quit',
    ];

    final drinkingOptions = const [
      'Non-drinker',
      'Social drinker',
      'Regular drinker',
      'Sober',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Material(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD6CDC7),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Edit Profile Details',
                      style: GoogleFonts.fredoka(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.lovyText,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // LOCATION / CITY
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'LOCATION / CITY',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.lovyMuted,
                            letterSpacing: 0.6,
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: isLocating
                              ? null
                              : () async {
                                  final messenger = ScaffoldMessenger.of(
                                    context,
                                  );
                                  setSheetState(() => isLocating = true);
                                  final res =
                                      await LocationService.requestAndSaveLocation();
                                  setSheetState(() {
                                    isLocating = false;
                                    if (res != null &&
                                        res.city != null &&
                                        res.city!.isNotEmpty) {
                                      cityController.text = res.city!;
                                    }
                                  });
                                  if (res != null &&
                                      res.city != null &&
                                      res.city!.isNotEmpty) {
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Detected location: ${res.city}',
                                        ),
                                      ),
                                    );
                                  }
                                },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isLocating)
                                  const SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Color(0xFFFF6A2A),
                                    ),
                                  )
                                else
                                  const Icon(
                                    Icons.my_location_rounded,
                                    size: 14,
                                    color: Color(0xFFFF6A2A),
                                  ),
                                const SizedBox(width: 4),
                                Text(
                                  isLocating
                                      ? 'Detecting...'
                                      : 'Use Current GPS',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFFFF6A2A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: cityController,
                      decoration: InputDecoration(
                        hintText: 'e.g. Kathmandu, New York',
                        prefixIcon: const Icon(
                          Icons.location_on_outlined,
                          color: Color(0xFFFF6A2A),
                        ),
                        filled: true,
                        fillColor: const Color(0xFFFBF6F2),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Color(0xFFEADBCE),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Color(0xFFFF6A2A),
                            width: 1.8,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // BIO
                    Text(
                      'ABOUT ME',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.lovyMuted,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: bioController,
                      maxLines: 4,
                      maxLength: 300,
                      decoration: InputDecoration(
                        hintText: 'Share a little about yourself...',
                        filled: true,
                        fillColor: const Color(0xFFFBF6F2),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Color(0xFFEADBCE),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Color(0xFFFF6A2A),
                            width: 1.8,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // OCCUPATION
                    Text(
                      'OCCUPATION / WORK',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.lovyMuted,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: occupationController,
                      decoration: InputDecoration(
                        hintText: 'e.g. Software Engineer, Designer',
                        filled: true,
                        fillColor: const Color(0xFFFBF6F2),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Color(0xFFEADBCE),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Color(0xFFFF6A2A),
                            width: 1.8,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // HEIGHT
                    Text(
                      'HEIGHT (FT & IN)',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.lovyMuted,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFBF6F2),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFFEADBCE),
                              ),
                            ),
                            child: DropdownButton<int>(
                              value: editFeet,
                              isExpanded: true,
                              underline: const SizedBox(),
                              icon: const Icon(
                                Icons.arrow_drop_down_rounded,
                                color: Color(0xFFFF6A2A),
                              ),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.lovyText,
                              ),
                              items: [3, 4, 5, 6, 7].map((f) {
                                return DropdownMenuItem(
                                  value: f,
                                  child: Text('$f ft'),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setSheetState(() {
                                    editFeet = val;
                                    hasHeight = true;
                                  });
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFBF6F2),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFFEADBCE),
                              ),
                            ),
                            child: DropdownButton<int>(
                              value: editInches,
                              isExpanded: true,
                              underline: const SizedBox(),
                              icon: const Icon(
                                Icons.arrow_drop_down_rounded,
                                color: Color(0xFFFF6A2A),
                              ),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.lovyText,
                              ),
                              items: List.generate(12, (i) => i).map((inch) {
                                return DropdownMenuItem(
                                  value: inch,
                                  child: Text('$inch in'),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setSheetState(() {
                                    editInches = val;
                                    hasHeight = true;
                                  });
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // SMOKING
                    Text(
                      'SMOKING',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.lovyMuted,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: smokingOptions.map((opt) {
                        final isSelected = editSmoking == opt;
                        return ChoiceChip(
                          label: Text(opt),
                          selected: isSelected,
                          onSelected: (sel) {
                            setSheetState(() => editSmoking = sel ? opt : '');
                          },
                          selectedColor: const Color(0xFFFFEADB),
                          backgroundColor: const Color(0xFFFBF6F2),
                          labelStyle: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? const Color(0xFFFF6A2A)
                                : AppColors.lovyText,
                          ),
                          side: BorderSide(
                            color: isSelected
                                ? const Color(0xFFFF6A2A)
                                : const Color(0xFFEADBCE),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // DRINKING
                    Text(
                      'DRINKING',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.lovyMuted,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: drinkingOptions.map((opt) {
                        final isSelected = editDrinking == opt;
                        return ChoiceChip(
                          label: Text(opt),
                          selected: isSelected,
                          onSelected: (sel) {
                            setSheetState(() => editDrinking = sel ? opt : '');
                          },
                          selectedColor: const Color(0xFFFFEADB),
                          backgroundColor: const Color(0xFFFBF6F2),
                          labelStyle: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? const Color(0xFFFF6A2A)
                                : AppColors.lovyText,
                          ),
                          side: BorderSide(
                            color: isSelected
                                ? const Color(0xFFFF6A2A)
                                : const Color(0xFFEADBCE),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.xl),

                    LovyPrimaryButton(
                      text: 'Save Changes',
                      onPressed: () async {
                        final newBio = bioController.text.trim();
                        final newCity = cityController.text.trim();
                        final newOcc = occupationController.text.trim();
                        int newHeightCm = 0;
                        if (hasHeight) {
                          newHeightCm = (((editFeet * 12) + editInches) * 2.54)
                              .round();
                        }

                        Navigator.of(ctx).pop();

                        final patch = <String, dynamic>{
                          'bio': newBio,
                          'city': newCity,
                          'occupation': newOcc,
                          'heightCm': newHeightCm,
                          'smoking': editSmoking,
                          'drinking': editDrinking,
                        };

                        setState(() {
                          _profile = _profile.copyWith(
                            bio: newBio,
                            city: newCity,
                            occupation: newOcc,
                            heightCm: newHeightCm,
                            smoking: editSmoking,
                            drinking: editDrinking,
                          );
                        });

                        await _profileRepo.updateMyProfile(patch);
                        _loadProfile();
                        _loadCompatibilityStatus();
                        _loadProfileStories();
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openSettingsSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD6CDC7),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Settings',
                  style: GoogleFonts.fredoka(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lovyText,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF2EC),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.notifications_active_outlined,
                      color: Color(0xFFFF6A2A),
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Notifications',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  subtitle: const Text(
                    'Push alerts, sounds & message updates',
                    style: TextStyle(color: Color(0xFF888888), fontSize: 12),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFFB0A6A0),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _openNotificationSettingsSheet();
                  },
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF2EC),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.shield_outlined,
                      color: Color(0xFFFF6A2A),
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Privacy & Security',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  subtitle: const Text(
                    'Account Centre, visibility & security',
                    style: TextStyle(color: Color(0xFF888888), fontSize: 12),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFFB0A6A0),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _openAccountCentreSheet();
                  },
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF2EC),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.support_agent_rounded,
                      color: Color(0xFFFF6A2A),
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Help & Support',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  subtitle: const Text(
                    'support@lovydate.fun',
                    style: TextStyle(color: Color(0xFF888888), fontSize: 12),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFFB0A6A0),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _handleHelpAndSupport();
                  },
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF2EC),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.switch_account_rounded,
                      color: Color(0xFFFF6A2A),
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Switch Account',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  subtitle: const Text(
                    'Log in to another LovyDate profile',
                    style: TextStyle(color: Color(0xFF888888), fontSize: 12),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFFB0A6A0),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _openSwitchAccountSheet();
                  },
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8.0),
                  child: Divider(color: Color(0xFFF0EAE4)),
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFEBEE),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.logout_rounded,
                      color: Colors.red,
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Log Out',
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    await ApiClient().clearTokens();
                    if (!mounted) return;
                    Navigator.of(context).pushNamedAndRemoveUntil(
                      AuthRoutes.welcome,
                      (route) => false,
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openSwitchAccountSheet() async {
    final savedAccounts = await ApiClient().getSavedAccounts();
    final currentUid = ApiClient().currentUserId ?? _profile.userId;

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          return Material(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD6CDC7),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Switch Account',
                          style: GoogleFonts.fredoka(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.lovyText,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF2EC),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${savedAccounts.length}/3 Accounts',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFFFF6A2A),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Store up to 3 accounts for instant 1-tap switching.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        color: AppColors.lovyMuted,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Saved Accounts List (Max 3)
                    ...savedAccounts.map((account) {
                      final isActive = account.userId == currentUid;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isActive
                              ? const Color(0xFFFFF6F2)
                              : const Color(0xFFFAF7F5),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isActive
                                ? const Color(0xFFFF6A2A)
                                : const Color(0xFFEADBCE),
                            width: isActive ? 1.5 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            ClipOval(
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: account.avatarUrl.isNotEmpty
                                    ? CachedNetworkImage(
                                        imageUrl: ApiConfig.resolveImageUrl(
                                          account.avatarUrl,
                                        ),
                                        fit: BoxFit.cover,
                                        memCacheWidth: 132,
                                        fadeInDuration: const Duration(
                                          milliseconds: 150,
                                        ),
                                        placeholder: (_, _) => Container(
                                          color: const Color(0xFFF3EDE8),
                                        ),
                                        errorWidget: (_, _, _) => Container(
                                          color: const Color(0xFFF3EDE8),
                                          child: const Icon(
                                            Icons.person,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      )
                                    : Container(
                                        color: const Color(0xFFF3EDE8),
                                        child: const Icon(
                                          Icons.person,
                                          color: Colors.grey,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    account.displayName.isNotEmpty
                                        ? account.displayName
                                        : 'Lovy User',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.lovyText,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isActive ? 'Active now' : 'Tap to switch',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: isActive
                                          ? const Color(0xFF00B894)
                                          : AppColors.lovyMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isActive)
                              const Icon(
                                Icons.check_circle_rounded,
                                color: Color(0xFFFF6A2A),
                                size: 24,
                              )
                            else
                              ElevatedButton(
                                onPressed: () async {
                                  Navigator.of(ctx).pop();
                                  WorldSocketService().disconnect();
                                  final switched = await ApiClient()
                                      .switchAccount(account);
                                  if (!mounted) return;
                                  if (!switched) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'That saved session expired. Please sign in again.',
                                        ),
                                      ),
                                    );
                                    Navigator.of(
                                      context,
                                    ).pushNamedAndRemoveUntil(
                                      AuthRoutes.welcome,
                                      (route) => false,
                                    );
                                    return;
                                  }
                                  Navigator.of(context).pushNamedAndRemoveUntil(
                                    AuthRoutes.discover,
                                    (route) => false,
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFF6A2A),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  elevation: 0,
                                ),
                                child: const Text(
                                  'Switch',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    }),

                    if (savedAccounts.length < 3) ...[
                      const SizedBox(height: 4),
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: Color(0xFFEADBCE)),
                        ),
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF7F3EF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: Color(0xFFFF6A2A),
                            size: 24,
                          ),
                        ),
                        title: const Text(
                          'Add / Log In to Another Account',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                        subtitle: const Text(
                          'Sign in with another email to save it here',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF888888),
                          ),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFFB0A6A0),
                        ),
                        onTap: () async {
                          Navigator.of(ctx).pop();
                          await ApiClient().clearTokens();
                          if (!mounted) return;
                          Navigator.of(context).pushNamedAndRemoveUntil(
                            AuthRoutes.welcome,
                            (route) => false,
                          );
                        },
                      ),
                    ],
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openNotificationSettingsSheet() async {
    final prefs = await SharedPreferences.getInstance();
    bool masterPush = prefs.getBool('notifications_enabled') ?? true;
    bool newMatches = prefs.getBool('notify_matches') ?? true;
    bool messages = prefs.getBool('notify_messages') ?? true;
    bool likes = prefs.getBool('notify_likes') ?? true;
    bool soundVibration = prefs.getBool('notify_sound') ?? true;

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Material(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.lg,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD6CDC7),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        const Icon(
                          Icons.notifications_active_rounded,
                          color: Color(0xFFFF6A2A),
                          size: 24,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Notification Preferences',
                          style: GoogleFonts.fredoka(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.lovyText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Control how and when you receive real-time updates.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        color: AppColors.lovyMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF8F5),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFFDE7DF)),
                      ),
                      child: SwitchListTile.adaptive(
                        activeTrackColor: const Color(0xFFFF6A2A),
                        title: Text(
                          'Enable Push Notifications',
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: AppColors.lovyText,
                          ),
                        ),
                        subtitle: Text(
                          masterPush
                              ? 'Notifications are active'
                              : 'All notifications are muted',
                          style: TextStyle(
                            fontSize: 12,
                            color: masterPush
                                ? const Color(0xFF2E7D32)
                                : Colors.red,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        value: masterPush,
                        onChanged: (val) async {
                          setSheetState(() => masterPush = val);
                          await prefs.setBool('notifications_enabled', val);
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SwitchListTile.adaptive(
                      activeTrackColor: const Color(0xFFFF6A2A),
                      title: const Text(
                        'New Matches',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'Notify when you get a mutual match',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF888888),
                        ),
                      ),
                      value: masterPush && newMatches,
                      onChanged: masterPush
                          ? (val) async {
                              setSheetState(() => newMatches = val);
                              await prefs.setBool('notify_matches', val);
                            }
                          : null,
                    ),
                    const Divider(height: 1),
                    SwitchListTile.adaptive(
                      activeTrackColor: const Color(0xFFFF6A2A),
                      title: const Text(
                        'Direct Messages',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'Notify when someone sends you a message',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF888888),
                        ),
                      ),
                      value: masterPush && messages,
                      onChanged: masterPush
                          ? (val) async {
                              setSheetState(() => messages = val);
                              await prefs.setBool('notify_messages', val);
                            }
                          : null,
                    ),
                    const Divider(height: 1),
                    SwitchListTile.adaptive(
                      activeTrackColor: const Color(0xFFFF6A2A),
                      title: const Text(
                        'Likes & Superlikes',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'Notify when your profile gets liked',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF888888),
                        ),
                      ),
                      value: masterPush && likes,
                      onChanged: masterPush
                          ? (val) async {
                              setSheetState(() => likes = val);
                              await prefs.setBool('notify_likes', val);
                            }
                          : null,
                    ),
                    const Divider(height: 1),
                    SwitchListTile.adaptive(
                      activeTrackColor: const Color(0xFFFF6A2A),
                      title: const Text(
                        'Sound & Vibration',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'Play sound and vibrate on alert',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF888888),
                        ),
                      ),
                      value: masterPush && soundVibration,
                      onChanged: masterPush
                          ? (val) async {
                              setSheetState(() => soundVibration = val);
                              await prefs.setBool('notify_sound', val);
                            }
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    SizedBox(
                      width: double.infinity,
                      child: LovyPrimaryButton(
                        text: 'Done',
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openAccountCentreSheet() async {
    final prefs = await SharedPreferences.getInstance();
    bool incognito = prefs.getBool('privacy_incognito') ?? false;
    bool showOnline = prefs.getBool('privacy_show_online') ?? true;
    bool showDistance = prefs.getBool('privacy_show_distance') ?? true;

    // Attempt to load live privacy settings from backend
    try {
      final res = await ApiClient().get('/profiles/privacy');
      if (res.data is Map) {
        final d = res.data as Map;
        if (d['isIncognito'] != null) {
          incognito = d['isIncognito'] == true;
          await prefs.setBool('privacy_incognito', incognito);
        }
        if (d['showOnline'] != null) {
          showOnline = d['showOnline'] == true;
          await prefs.setBool('privacy_show_online', showOnline);
        }
        if (d['showDistance'] != null) {
          showDistance = d['showDistance'] == true;
          await prefs.setBool('privacy_show_distance', showDistance);
        }
      }
    } catch (_) {}

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          Future<void> syncPrivacySettings() async {
            try {
              await ApiClient().patch(
                '/profiles/privacy',
                body: {
                  'isIncognito': incognito,
                  'showOnline': showOnline,
                  'showDistance': showDistance,
                },
              );
            } catch (_) {}
          }

          return Material(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.lg,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD6CDC7),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        const Icon(
                          Icons.admin_panel_settings_rounded,
                          color: Color(0xFFFF6A2A),
                          size: 26,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Account Centre',
                          style: GoogleFonts.fredoka(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.lovyText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Manage your account security, privacy settings & personal data.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        color: AppColors.lovyMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Account Summary Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF6F2),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFFDE7DF)),
                      ),
                      child: Row(
                        children: [
                          ClipOval(
                            child: SizedBox(
                              width: 44,
                              height: 44,
                              child: _profile.photos.isNotEmpty
                                  ? CachedNetworkImage(
                                      imageUrl: ApiConfig.resolveImageUrl(
                                        _profile.photos.first,
                                      ),
                                      fit: BoxFit.cover,
                                      memCacheWidth: 132,
                                      fadeInDuration: const Duration(
                                        milliseconds: 150,
                                      ),
                                      placeholder: (_, _) => Container(
                                        color: const Color(0xFFFF6A2A),
                                      ),
                                      errorWidget: (_, _, _) => Container(
                                        color: const Color(0xFFFF6A2A),
                                        child: const Icon(
                                          Icons.person,
                                          color: Colors.white,
                                        ),
                                      ),
                                    )
                                  : Container(
                                      color: const Color(0xFFFF6A2A),
                                      child: const Icon(
                                        Icons.person,
                                        color: Colors.white,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _profile.displayName.isNotEmpty
                                      ? _profile.displayName
                                      : 'LovyDate User',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.lovyText,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Account ID: ${_profile.id.isNotEmpty ? _profile.id : ApiClient().currentUserId ?? 'Active'}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF888888),
                                    fontFamily: 'monospace',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.copy_rounded,
                              size: 18,
                              color: Color(0xFFFF6A2A),
                            ),
                            tooltip: 'Copy ID',
                            onPressed: () {
                              final idToCopy = _profile.id.isNotEmpty
                                  ? _profile.id
                                  : (ApiClient().currentUserId ?? '');
                              if (idToCopy.isNotEmpty) {
                                Clipboard.setData(
                                  ClipboardData(text: idToCopy),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Account ID copied to clipboard',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    Text(
                      'PRIVACY CONTROLS',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF888888),
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    SwitchListTile.adaptive(
                      activeTrackColor: const Color(0xFFFF6A2A),
                      title: const Text(
                        'Incognito Mode',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'Hide your profile from new Discover recommendations',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF888888),
                        ),
                      ),
                      value: incognito,
                      onChanged: (val) async {
                        setSheetState(() => incognito = val);
                        await prefs.setBool('privacy_incognito', val);
                        syncPrivacySettings();
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile.adaptive(
                      activeTrackColor: const Color(0xFFFF6A2A),
                      title: const Text(
                        'Show Online Status',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'Allow matches to see when you are active',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF888888),
                        ),
                      ),
                      value: showOnline,
                      onChanged: (val) async {
                        setSheetState(() => showOnline = val);
                        await prefs.setBool('privacy_show_online', val);
                        syncPrivacySettings();
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile.adaptive(
                      activeTrackColor: const Color(0xFFFF6A2A),
                      title: const Text(
                        'Show Distance',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'Display approximate distance on your profile card',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF888888),
                        ),
                      ),
                      value: showDistance,
                      onChanged: (val) async {
                        setSheetState(() => showDistance = val);
                        await prefs.setBool('privacy_show_distance', val);
                        syncPrivacySettings();
                      },
                    ),

                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'SECURITY & DATA',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF888888),
                        letterSpacing: 0.8,
                      ),
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.block_rounded,
                        color: Color(0xFFFF6A2A),
                      ),
                      title: const Text(
                        'Blocked Accounts',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'View and manage accounts you have blocked',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF888888),
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: Color(0xFFB0A6A0),
                      ),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const BlockedAccountsScreen(),
                          ),
                        );
                      },
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.lock_reset_rounded,
                        color: Color(0xFFFF6A2A),
                      ),
                      title: const Text(
                        'Change Password / Reset Code',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: Color(0xFFB0A6A0),
                      ),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        Navigator.of(
                          context,
                        ).pushNamed(AuthRoutes.forgotPassword);
                      },
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.cleaning_services_rounded,
                        color: Color(0xFFFF6A2A),
                      ),
                      title: const Text(
                        'Clear Offline Profile Cache',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: Color(0xFFB0A6A0),
                      ),
                      onTap: () async {
                        Navigator.of(ctx).pop();
                        final sm = ScaffoldMessenger.of(context);
                        final sp = await SharedPreferences.getInstance();
                        await sp.remove('cached_my_profile_v1');
                        if (!mounted) return;
                        sm.showSnackBar(
                          const SnackBar(
                            content: Text('Offline profile cache cleared'),
                          ),
                        );
                        _loadProfile();
                        _loadCompatibilityStatus();
                        _loadProfileStories();
                      },
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.delete_forever_rounded,
                        color: Colors.red,
                      ),
                      title: const Text(
                        'Delete Account',
                        style: TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'Permanently remove your profile and matches',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF888888),
                        ),
                      ),
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (dCtx) => AlertDialog(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            title: const Text(
                              'Delete Account?',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            content: const Text(
                              'Are you sure you want to permanently delete your LovyDate account? This action cannot be undone and will delete all your photos, matches, and chats.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(dCtx).pop(),
                                child: const Text(
                                  'Cancel',
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                ),
                                onPressed: () async {
                                  final messenger = ScaffoldMessenger.of(
                                    context,
                                  );
                                  final dialogNavigator = Navigator.of(dCtx);
                                  final parentNavigator = Navigator.of(ctx);
                                  final appNavigator = Navigator.of(context);
                                  final userId = _profile.id;

                                  if (userId.isEmpty) {
                                    messenger.showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Unable to identify your account. Please try again.',
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  final response = await ApiClient().delete(
                                    '/profiles/me',
                                  );
                                  if (!mounted) return;

                                  if (!response.isSuccess) {
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          response.errorMessage ??
                                              'Account deletion failed. Please try again.',
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  await ApiClient().removeSavedAccount(userId);
                                  await ApiClient().clearTokens();
                                  if (!mounted) return;

                                  dialogNavigator.pop();
                                  parentNavigator.pop();
                                  appNavigator.pushNamedAndRemoveUntil(
                                    AuthRoutes.welcome,
                                    (route) => false,
                                  );
                                },
                                child: const Text(
                                  'Delete Permanently',
                                  style: TextStyle(color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _handleHelpAndSupport() async {
    const supportEmail = 'support@lovydate.fun';
    final userIdentifier = _profile.id.isNotEmpty
        ? _profile.id
        : (ApiClient().currentUserId ?? 'N/A');
    final Uri mailUri = Uri(
      scheme: 'mailto',
      path: supportEmail,
      queryParameters: {
        'subject': 'LovyDate Support & Inquiries',
        'body':
            'Hi LovyDate Support Team,\n\n[Please describe your issue or feedback here]\n\n---\nUser ID: $userIdentifier\nPlatform: ${kIsWeb ? 'Web' : Platform.operatingSystem}\nApp: LovyDate v1.0.0',
      },
    );

    try {
      final launched = await launchUrl(
        mailUri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        _showSupportDialog(supportEmail);
      }
    } catch (_) {
      if (mounted) {
        _showSupportDialog(supportEmail);
      }
    }
  }

  void _showSupportDialog(String email) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(
              Icons.support_agent_rounded,
              color: Color(0xFFFF6A2A),
              size: 28,
            ),
            const SizedBox(width: 10),
            Text(
              'Help & Support',
              style: GoogleFonts.fredoka(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'We are here to help! Send us an email directly at:',
              style: TextStyle(fontSize: 14, color: Color(0xFF444444)),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF2EC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFD9CC)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.mail_outline_rounded,
                    color: Color(0xFFFF6A2A),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SelectableText(
                      email,
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFFF6A2A),
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Our team usually responds within 24 hours.',
              style: TextStyle(fontSize: 12, color: Color(0xFF888888)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: email));
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Support email copied to clipboard!'),
                ),
              );
            },
            child: const Text(
              'Copy Email',
              style: TextStyle(
                color: Color(0xFFFF6A2A),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildImageWidget(String photoUrl) {
    final resolvedUrl = ApiConfig.resolveImageUrl(photoUrl);
    if (resolvedUrl.isEmpty) {
      return Container(
        color: const Color(0xFFF3EDE8),
        child: const Center(
          child: Icon(
            Icons.person_rounded,
            color: AppColors.lovyMuted,
            size: 40,
          ),
        ),
      );
    }

    if (resolvedUrl.startsWith('http://') ||
        resolvedUrl.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: resolvedUrl,
        fit: BoxFit.cover,
        memCacheWidth: 900,
        fadeInDuration: const Duration(milliseconds: 150),
        placeholder: (_, _) => Container(color: const Color(0xFFF3EDE8)),
        errorWidget: (_, _, _) => Container(
          color: const Color(0xFFF3EDE8),
          child: const Center(
            child: Icon(
              Icons.person_rounded,
              color: AppColors.lovyMuted,
              size: 40,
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
              Icons.person_rounded,
              color: AppColors.lovyMuted,
              size: 40,
            ),
          ),
        ),
      );
    }

    return Container(
      color: const Color(0xFFF3EDE8),
      child: const Center(
        child: Icon(Icons.person_rounded, color: AppColors.lovyMuted, size: 40),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Color(0xFFFF6A2A),
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadProfile,
                      color: const Color(0xFFFF6A2A),
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 8),
                            _buildUserHeroCard(),
                            if (_profile.completionPercentage < 100) ...[
                              const SizedBox(height: AppSpacing.lg),
                              _buildCompletionCard(),
                            ],
                            const SizedBox(height: AppSpacing.xl),
                            _buildAboutMeSection(),
                            const SizedBox(height: AppSpacing.xl),
                            _buildCompatibilitySection(),
                            const SizedBox(height: AppSpacing.xl),
                            _buildMyPhotosSection(),
                            const SizedBox(height: AppSpacing.xl),
                            _buildInterestsSection(),
                            const SizedBox(height: AppSpacing.xl),
                            _buildMyPostsSection(),
                            const SizedBox(height: 32),
                          ],
                        ),
                      ),
                    ),
            ),
            if (!widget.isEmbedded) _buildBottomNav(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 8,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Semantics(
            label: 'Settings',
            button: true,
            child: GestureDetector(
              onTap: _openSettingsSheet,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.settings_outlined,
                  color: Color(0xFFFF6A2A),
                  size: 26,
                ),
              ),
            ),
          ),
          RichText(
            text: TextSpan(
              style: GoogleFonts.fredoka(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
              children: const [
                TextSpan(
                  text: 'Lovy',
                  style: TextStyle(color: Color(0xFFFF6A2A)),
                ),
                TextSpan(
                  text: 'Date',
                  style: TextStyle(color: Color(0xFFFF4124)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 42),
        ],
      ),
    );
  }

  Widget _buildUserHeroCard() {
    final avatarUrl = _profile.photos.isNotEmpty ? _profile.photos.first : '';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF6F2),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFDE7DF), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF6A2A).withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  GestureDetector(
                    onTap: _myStoryUser != null
                        ? _openMyStory
                        : avatarUrl.isNotEmpty
                        ? () => ImageViewerScreen.show(
                            context,
                            images: _profile.photos,
                            initialIndex: 0,
                            title: _profile.displayName,
                          )
                        : _showAddPhotoSheet,
                    child: Container(
                      width: 88,
                      height: 88,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: _myStoryUser != null
                            ? const LinearGradient(
                                colors: [
                                  Color(0xFFFF6338),
                                  Color(0xFFFFB15C),
                                  Color(0xFFE1306C),
                                ],
                              )
                            : null,
                        color: _myStoryUser == null ? Colors.white : null,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipOval(child: _buildImageWidget(avatarUrl)),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: GestureDetector(
                      onTap: _showEditMainPhotoSheet,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFF7A28), Color(0xFFFF4124)],
                          ),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          color: Colors.white,
                          size: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _profile.displayName.isNotEmpty
                                ? _profile.displayName
                                : 'My Profile',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.lovyText,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (_profile.displayName.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.verified_rounded,
                            color: Color(0xFFFF6A2A),
                            size: 20,
                          ),
                        ],
                      ],
                    ),
                    if (_profile.age > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.cake_outlined,
                              color: Color(0xFFFF6A2A),
                              size: 15,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '${_profile.age} years old',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF6B6B6B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Builder(
                      builder: (context) {
                        final parts = <String>[];
                        if (_profile.city.isNotEmpty) {
                          parts.add(_profile.city);
                        }
                        if (_profile.genderFormatted.isNotEmpty) {
                          parts.add(_profile.genderFormatted);
                        }
                        if (parts.isEmpty) return const SizedBox.shrink();

                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                color: Color(0xFFFF6A2A),
                                size: 15,
                              ),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  parts.join('.'),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF6B6B6B),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFFFF6A2A),
                size: 24,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(height: 1, color: const Color(0xFFF0DFD7)),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem(
                Icons.favorite_border_rounded,
                _profile.likesCount.toString(),
                'Likes',
              ),
              Container(width: 1, height: 32, color: const Color(0xFFF0DFD7)),
              _buildStatItem(
                Icons.group_outlined,
                _profile.matchesCount.toString(),
                'Matches',
              ),
              Container(width: 1, height: 32, color: const Color(0xFFF0DFD7)),
              _buildStatItem(
                Icons.chat_bubble_outline_rounded,
                _profile.conversationsCount.toString(),
                'Conversations',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(IconData icon, String count, String label) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: const Color(0xFFFF6A2A)),
            const SizedBox(width: 5),
            Text(
              count,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.lovyText,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.lovyMuted,
          ),
        ),
      ],
    );
  }

  void _handleCompleteProfileTap() {
    if (_profile.photos.length < 2) {
      _showAddPhotoSheet();
    } else {
      _openEditProfileSheet();
    }
  }

  Widget _buildCompletionCard() {
    if (_profile.completionPercentage >= 100) {
      return const SizedBox.shrink();
    }

    String missingHint = 'Add more details to complete your profile.';
    if (_profile.photos.length < 2) {
      missingHint = 'Add at least 2 photos to stand out.';
    } else if (_profile.city.isEmpty) {
      missingHint = 'Add your location or city.';
    } else if (_profile.bio.isEmpty) {
      missingHint = 'Add a bio to share your story.';
    } else if (_profile.heightCm <= 0 &&
        _profile.occupation.isEmpty &&
        _profile.smoking.isEmpty &&
        _profile.drinking.isEmpty) {
      missingHint = 'Add occupation, height, or lifestyle habits.';
    } else if (_profile.interests.length < 3) {
      missingHint = 'Select 3 or more interests.';
    }

    return GestureDetector(
      onTap: _handleCompleteProfileTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF8F5),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFFDE7DF)),
        ),
        child: Row(
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 46,
                  height: 46,
                  child: CircularProgressIndicator(
                    value:
                        (_profile.completionPercentage > 0
                            ? _profile.completionPercentage
                            : 70) /
                        100.0,
                    strokeWidth: 3.5,
                    backgroundColor: const Color(0xFFFFE5DA),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFFFF6A2A),
                    ),
                  ),
                ),
                Text(
                  '${_profile.completionPercentage > 0 ? _profile.completionPercentage : 70}%',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFFF6A2A),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Complete your profile',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E1E1E),
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    missingHint,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      color: const Color(0xFF757575),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFF7A28), Color(0xFFFF4124)],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Complete now',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: 3),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white,
                    size: 14,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAboutMeSection() {
    final chips = <Widget>[];
    if (_profile.occupation.isNotEmpty) {
      chips.add(
        _buildInfoChip(Icons.work_outline_rounded, _profile.occupation),
      );
    }
    if (_profile.heightCm > 0) {
      chips.add(
        _buildInfoChip(
          Icons.straighten_outlined,
          _profile.heightFormatted.isNotEmpty
              ? '${_profile.heightFormatted} (${_profile.heightCm} cm)'
              : '${_profile.heightCm} cm',
        ),
      );
    }
    if (_profile.smoking.isNotEmpty) {
      chips.add(_buildInfoChip(Icons.eco_outlined, _profile.smoking));
    }
    if (_profile.drinking.isNotEmpty) {
      chips.add(_buildInfoChip(Icons.local_bar_outlined, _profile.drinking));
    }
    if (_profile.pets.isNotEmpty) {
      chips.add(_buildInfoChip(Icons.pets_outlined, _profile.pets));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'About me',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.lovyText,
              ),
            ),
            GestureDetector(
              onTap: _openEditProfileSheet,
              child: const Text(
                'Edit',
                style: TextStyle(
                  color: Color(0xFFFF6A2A),
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          _profile.bio.isNotEmpty ? _profile.bio : 'No bio added yet.',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            height: 1.45,
            color: const Color(0xFF4A4A4A),
          ),
        ),
        if (chips.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: chips),
        ],
      ],
    );
  }

  Widget _buildInfoChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF6F2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEADBCE)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: const Color(0xFFFF6A2A)),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.lovyText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMyPhotosSection() {
    final photos = _profile.photos;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'My photos (${photos.length}/6)',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.lovyText,
              ),
            ),
            GestureDetector(
              onTap: _showAddPhotoSheet,
              child: const Text(
                'Edit',
                style: TextStyle(
                  color: Color(0xFFFF6A2A),
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 124,
          child: ListView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            children: [
              ...photos.asMap().entries.map((entry) {
                final idx = entry.key;
                final p = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Stack(
                    children: [
                      GestureDetector(
                        onTap: () => ImageViewerScreen.show(
                          context,
                          images: photos,
                          initialIndex: idx,
                          title: _profile.displayName,
                        ),
                        child: Container(
                          width: 90,
                          height: 124,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: _buildImageWidget(p),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: () => _deletePhoto(idx),
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                              size: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              if (photos.length < 6)
                GestureDetector(
                  onTap: _showAddPhotoSheet,
                  child: Container(
                    width: 90,
                    height: 124,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF2EC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFFFD1C0),
                        width: 1.2,
                      ),
                    ),
                    child: _isUploadingPhoto
                        ? const Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Color(0xFFFF6A2A),
                                ),
                              ),
                            ),
                          )
                        : const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_rounded,
                                color: Color(0xFFFF6A2A),
                                size: 28,
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Add photo',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFFF6A2A),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInterestsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Interests',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.lovyText,
              ),
            ),
            GestureDetector(
              onTap: _openEditInterestsSheet,
              child: Text(
                _profile.interests.isEmpty ? '+ Add' : 'Edit',
                style: const TextStyle(
                  color: Color(0xFFFF6A2A),
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_profile.interests.isEmpty)
          GestureDetector(
            onTap: _openEditInterestsSheet,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF2EC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFFD8C2)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded, color: Color(0xFFFF6A2A), size: 18),
                  SizedBox(width: 6),
                  Text(
                    'Add your interests',
                    style: TextStyle(
                      color: Color(0xFFFF6A2A),
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _profile.interests.map((interest) {
              final icon = _getInterestIcon(interest);
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFBF6F2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFEADBCE)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 14, color: const Color(0xFFFF6A2A)),
                    const SizedBox(width: 6),
                    Text(
                      interest,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.lovyText,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildMyPostsSection() {
    final posts = _profile.posts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(
                  'My Posts',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.lovyText,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF2EC),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${posts.length}',
                    style: const TextStyle(
                      color: Color(0xFFFF6A2A),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            if (posts.isNotEmpty)
              GestureDetector(
                onTap: () {
                  if (widget.onTabSelected != null) {
                    widget.onTabSelected!(3);
                  } else {
                    Navigator.of(context).pushReplacementNamed(AuthRoutes.feed);
                  }
                },
                child: const Text(
                  'Feed View',
                  style: TextStyle(
                    color: Color(0xFFFF6A2A),
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (posts.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFFBF8F6),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFF3ECE6)),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.style_outlined,
                  size: 36,
                  color: Color(0xFFD6CDC7),
                ),
                const SizedBox(height: 8),
                Text(
                  'No Posts Shared Yet',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lovyText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Share your moments in Feed to show up here.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: AppColors.lovyMuted,
                  ),
                ),
              ],
            ),
          )
        else
          SizedBox(
            height: 210,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: posts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (ctx, idx) {
                final p = posts[idx];
                return GestureDetector(
                  onTap: () {
                    if (p.photos.isNotEmpty) {
                      ImageViewerScreen.show(
                        context,
                        images: p.photos,
                        title: p.content.isNotEmpty ? p.content : 'Post Photo',
                      );
                    }
                  },
                  child: Container(
                    width: 155,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.07),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _buildImageWidget(
                            p.photos.isNotEmpty ? p.photos.first : '',
                          ),
                          Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Color(0x33000000),
                                  Color(0xD9000000),
                                ],
                                stops: [0.35, 0.6, 1.0],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 10,
                            right: 10,
                            bottom: 10,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (p.content.isNotEmpty)
                                  Text(
                                    p.content,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                      height: 1.25,
                                    ),
                                  ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.favorite_rounded,
                                      color: Color(0xFFFF4124),
                                      size: 14,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${p.likesCount}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    const Icon(
                                      Icons.chat_bubble_rounded,
                                      color: Colors.white,
                                      size: 13,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${p.commentsCount}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  IconData _getInterestIcon(String interest) {
    final lower = interest.toLowerCase();
    if (lower.contains('travel')) return Icons.flight_takeoff_rounded;
    if (lower.contains('music')) return Icons.music_note_rounded;
    if (lower.contains('photo')) return Icons.camera_alt_outlined;
    if (lower.contains('hike') || lower.contains('hiking')) {
      return Icons.terrain_outlined;
    }
    if (lower.contains('read') || lower.contains('book')) {
      return Icons.menu_book_rounded;
    }
    if (lower.contains('coffee')) return Icons.local_cafe_outlined;
    if (lower.contains('movie') || lower.contains('film')) {
      return Icons.movie_outlined;
    }
    return Icons.auto_awesome;
  }

  Widget _buildBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(
            color: Colors.black.withValues(alpha: 0.05),
            width: 1.0,
          ),
        ),
      ),
      padding: const EdgeInsets.only(top: 8, bottom: 18),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildNavItem(0, Icons.home_outlined, 'Discover'),
          _buildNavItem(1, Icons.favorite_border_rounded, 'Matches'),
          _buildNavItem(2, Icons.chat_bubble_outline_rounded, 'Chat'),
          _buildNavItem(3, Icons.style_outlined, 'Feed'),
          _buildNavItem(4, Icons.person_rounded, 'Profile'),
        ],
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = index == 4;
    final color = isSelected
        ? const Color(0xFFFF6A2A)
        : const Color(0xFF757575);

    return InkWell(
      onTap: () {
        if (widget.onTabSelected != null) {
          widget.onTabSelected!(index);
          return;
        }
        if (index == 0) {
          Navigator.of(context).pushReplacementNamed(AuthRoutes.discover);
        } else if (index == 1) {
          Navigator.of(context).pushReplacementNamed(AuthRoutes.matches);
        } else if (index == 3) {
          Navigator.of(context).pushReplacementNamed(AuthRoutes.feed);
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 3),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
