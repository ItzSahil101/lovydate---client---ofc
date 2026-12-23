import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../network/api_client.dart';

class LocationResult {
  final double latitude;
  final double longitude;
  final String? city;
  final String? countryCode;
  final bool isGranted;

  const LocationResult({
    required this.latitude,
    required this.longitude,
    this.city,
    this.countryCode,
    required this.isGranted,
  });
}

class LocationService {
  static Future<Map<String, String>> reverseGeocode(
    double latitude,
    double longitude,
  ) async {
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=$latitude&lon=$longitude&zoom=10&addressdetails=1&accept-language=en',
      );
      final response = await http
          .get(
            url,
            headers: {'User-Agent': 'LovyDateApp/1.0 (support@lovydate.fun)'},
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final address = data['address'] as Map<String, dynamic>?;
        if (address != null) {
          final city =
              (address['city'] ??
                      address['town'] ??
                      address['municipality'] ??
                      address['village'] ??
                      address['county'] ??
                      address['suburb'] ??
                      address['state_district'] ??
                      address['state'])
                  ?.toString()
                  .trim();
          final countryCode = address['country_code']
              ?.toString()
              .toUpperCase()
              .trim();
          return {
            if (city != null && city.isNotEmpty) 'city': city,
            if (countryCode != null && countryCode.isNotEmpty)
              'countryCode': countryCode,
          };
        }
      }
    } catch (_) {}
    return {};
  }

  static Future<LocationResult?> resolveAndSaveCity(String city) async {
    try {
      final normalizedCity = city.trim().toLowerCase();

      // District-centre fallback for broad district selections.
      final districtCenters = <String, List<double>>{
        'dang': [27.97808, 82.44535],
        'morang': [26.6287, 87.4361],
      };

      double latitude;
      double longitude;

      final districtCoordinates = districtCenters[normalizedCity];

      if (districtCoordinates != null) {
        latitude = districtCoordinates[0];
        longitude = districtCoordinates[1];
      } else {
        final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
          'format': 'jsonv2',
          'q': '$city, Nepal',
          'countrycodes': 'np',
          'limit': '1',
          'addressdetails': '1',
        });

        final response = await http
            .get(
              uri,
              headers: {'User-Agent': 'LovyDateApp/1.0 (support@lovydate.fun)'},
            )
            .timeout(const Duration(seconds: 8));

        if (response.statusCode != 200) return null;

        final results = jsonDecode(response.body) as List;
        if (results.isEmpty) return null;

        final result = results.first;
        latitude = double.parse(result['lat'].toString());
        longitude = double.parse(result['lon'].toString());
      }

      await ApiClient().post(
        '/onboarding/location',
        body: {
          'latitude': latitude,
          'longitude': longitude,
          'city': city,
          'countryCode': 'NP',
        },
      );

      return LocationResult(
        latitude: latitude,
        longitude: longitude,
        city: city,
        countryCode: 'NP',
        isGranted: true,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<LocationResult?> requestAndSaveLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return null;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );

      final geoInfo = await reverseGeocode(
        position.latitude,
        position.longitude,
      );
      final city = geoInfo['city'] ?? (kIsWeb ? 'Online' : null);
      final countryCode =
          geoInfo['countryCode'] ??
          (position.latitude >= 26.3 &&
                  position.latitude <= 30.5 &&
                  position.longitude >= 80.0 &&
                  position.longitude <= 88.3
              ? 'NP'
              : null);

      await ApiClient().post(
        '/onboarding/location',
        body: {
          'latitude': position.latitude,
          'longitude': position.longitude,
          'city': city,
          'countryCode': ?countryCode,
        },
      );

      return LocationResult(
        latitude: position.latitude,
        longitude: position.longitude,
        city: city,
        countryCode: countryCode,
        isGranted: true,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<String?> getCurrentCity() async {
    try {
      final loc = await requestAndSaveLocation();
      if (loc?.city != null && loc!.city!.isNotEmpty) {
        return loc.city;
      }
    } catch (_) {}
    return null;
  }
}
