import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/lovy_outlined_button.dart';
import '../../../../core/widgets/lovy_primary_button.dart';
import '../../../auth/auth_routes.dart';

// All major cities / districts of Nepal, grouped roughly by region and
// sorted so the most-populated appear first.
const List<String> _nepalCities = [
  // Bagmati Province
  'Kathmandu',
  'Lalitpur (Patan)',
  'Bhaktapur',
  'Kirtipur',
  'Madhyapur Thimi',
  'Hetauda',
  'Bharatpur',
  'Narayanghat',
  'Ratnanagar',
  'Dhulikhel',
  'Banepa',
  'Nuwakot',
  'Trisuli',
  'Bidur',
  'Dhading (Nilkantha)',
  'Charikot',
  'Sindhupalchowk',
  'Kamalamai',
  'Kalaiya',
  'Simara',
  // Gandaki Province
  'Pokhara',
  'Damauli',
  'Waling',
  'Baglung',
  'Beni',
  'Gorkha',
  'Besisahar',
  'Jomsom',
  'Tansen (Palpa)',
  'Syangja',
  // Province No. 1 (Koshi)
  'Biratnagar',
  'Dharan',
  'Itahari',
  'Birtamod',
  'Damak',
  'Urlabari',
  'Mechinagar',
  'Bhadrapur',
  'Inaruwa',
  'Rajbiraj',
  'Lahan',
  'Gaighat',
  'Diktel',
  'Salleri',
  'Chainpur',
  'Taplejung',
  'Phidim',
  'Ilam',
  // Madhesh Province
  'Birgunj',
  'Janakpur',
  'Gaur',
  'Malangwa',
  'Bardibas',
  'Jaleshwar',
  'Lalbandi',
  'Siraha',
  'Rajbiraj',
  'Saptari',
  'Mahottari',
  'Sarlahi',
  'Rautahat',
  'Bara',
  'Parsa',
  // Lumbini Province
  'Butwal',
  'Siddharthanagar (Bhairahawa)',
  'Tulsipur',
  'Nepalgunj',
  'Kohalpur',
  'Tansen',
  'Dang',
  'Kapilvastu',
  'Arghakhanchi',
  'Gulmi',
  'Pyuthan',
  'Rolpa',
  'Rukum (East)',
  // Karnali Province
  'Birendranagar (Surkhet)',
  'Jumla',
  'Dailekh',
  'Jajarkot',
  'Salyan',
  'Musikot',
  'Kalikot',
  'Mugu',
  'Humla',
  'Dolpa',
  'Sanfebagar',
  // Sudurpashchim Province
  'Dhangadhi',
  'Mahendranagar',
  'Tikapur',
  'Lamki',
  'Attariya',
  'Dipayal (Doti)',
  'Dadeldhura',
  'Darchula',
  'Baitadi',
  'Bajhang',
  'Bajura',
  'Achham',
  'Martadi',
];

class LocationPermissionScreen extends StatefulWidget {
  const LocationPermissionScreen({super.key});

  @override
  State<LocationPermissionScreen> createState() =>
      _LocationPermissionScreenState();
}

class _LocationPermissionScreenState extends State<LocationPermissionScreen> {
  bool _isRequesting = false;
  // Filtered list for the search field inside the city picker
  List<String> _filteredCities = _nepalCities;

  Future<void> _handleEnableLocation() async {
    setState(() => _isRequesting = true);
    try {
      await LocationService.requestAndSaveLocation();
    } catch (_) {}
    if (!mounted) return;
    _proceedToDiscover();
  }

  void _handleChooseCity() {
    // Reset filter every time the sheet opens
    _filteredCities = _nepalCities;
    final customCityController = TextEditingController();
    final searchController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Material(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppSpacing.radiusXl),
              ),
              child: DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.75,
                minChildSize: 0.4,
                maxChildSize: 0.95,
                builder: (_, scrollController) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpacing.xl, AppSpacing.md, AppSpacing.xl, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // â”€â”€ Handle bar â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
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
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'Select Your City',
                          style: GoogleFonts.fredoka(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.lovyText,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // â”€â”€ Manual entry row â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: customCityController,
                                decoration: InputDecoration(
                                  hintText: 'Type your city...',
                                  filled: true,
                                  fillColor: const Color(0xFFFBF6F2),
                                  prefixIcon: const Icon(
                                      Icons.location_city_rounded,
                                      color: AppColors.lovyOrange),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: const BorderSide(
                                        color: Color(0xFFEADBCE)),
                                  ),
                                  contentPadding:
                                      const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 12),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.lovyOrange,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 14),
                              ),
                              onPressed: () async {
                                final text =
                                    customCityController.text.trim();
                                if (text.isNotEmpty) {
                                  Navigator.of(ctx).pop();
                                  await _saveCity(text);
                                }
                              },
                              child: const Text('Save',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // â”€â”€ Search filter â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
                        TextField(
                          controller: searchController,
                          onChanged: (val) {
                            final q = val.trim().toLowerCase();
                            setSheetState(() {
                              _filteredCities = q.isEmpty
                                  ? _nepalCities
                                  : _nepalCities
                                      .where((c) =>
                                          c.toLowerCase().contains(q))
                                      .toList();
                            });
                          },
                          decoration: InputDecoration(
                            hintText: 'Search city...',
                            hintStyle: const TextStyle(
                                color: Color(0xFF8E8E93), fontSize: 13),
                            prefixIcon: const Icon(Icons.search_rounded,
                                color: AppColors.lovyOrange, size: 20),
                            filled: true,
                            fillColor: const Color(0xFFF7F2EE),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),

                        // â”€â”€ Section label â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
                        Text(
                          'CITIES OF NEPAL',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.lovyMuted,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 4),

                        // â”€â”€ Scrollable city list â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
                        Expanded(
                          child: _filteredCities.isEmpty
                              ? Center(
                                  child: Text(
                                    'No matching city found.\nType above to save a custom name.',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13.5,
                                      color: const Color(0xFF8E8E93),
                                      height: 1.4,
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  controller: scrollController,
                                  itemCount: _filteredCities.length,
                                  itemBuilder: (_, idx) {
                                    final city = _filteredCities[idx];
                                    return ListTile(
                                      dense: true,
                                      leading: const Icon(
                                        Icons.location_on_outlined,
                                        color: AppColors.lovyOrange,
                                        size: 20,
                                      ),
                                      title: Text(
                                        city,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14),
                                      ),
                                      onTap: () async {
                                        Navigator.of(ctx).pop();
                                        await _saveCity(city);
                                      },
                                    );
                                  },
                                ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _saveCity(String city) async {
    final result = await LocationService.resolveAndSaveCity(city);

    if (!mounted) return;

    if (result == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not find that city. Please try again.'),
        ),
      );
      return;
    }

    _proceedToDiscover();
  }
  void _proceedToDiscover() {
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AuthRoutes.discover, (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lovyBackground,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Spacer(flex: 2),
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0E6),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.lovyOrange.withValues(alpha: 0.25),
                    width: 2.0,
                  ),
                ),
                child: const Icon(
                  Icons.location_on_outlined,
                  color: AppColors.lovyOrange,
                  size: 48,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                'Discover people nearby',
                textAlign: TextAlign.center,
                style: GoogleFonts.fredoka(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lovyText,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'LovyDate uses your approximate location to recommend people near you. Your exact location is never shown on your profile.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: AppColors.lovyMuted,
                      height: 1.45,
                    ),
              ),
              const Spacer(flex: 3),
              LovyPrimaryButton(
                text: 'Enable Location',
                isLoading: _isRequesting,
                onPressed: _handleEnableLocation,
              ),
              const SizedBox(height: AppSpacing.sm),
              LovyOutlinedButton(
                text: 'Choose City Instead',
                onPressed: _handleChooseCity,
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }
}
