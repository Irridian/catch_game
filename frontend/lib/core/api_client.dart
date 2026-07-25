import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class ApiClient {
  // Твой локальный IP адрес бэкенда FastAPI
  static const String baseUrl = 'https://garage-which-consumer-slightly.trycloudflare.com/api/v1';
  
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 120),
      receiveTimeout: const Duration(seconds: 120),
    ),
  );

  Future<Map<String, dynamic>?> sendCatchRequest({
    required String animalType,
    required String photoUrl,
    required double bonusChance,
    required String jwtToken,
    double? latitude,
    double? longitude,
  }) async {
    try {
      final response = await _dio.post(
        '/catch/',
        data: {
          'animal_type': animalType,
          'original_photo_url': photoUrl,
          'bonus_chance': bonusChance,
          'latitude': latitude,
          'longitude': longitude,
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $jwtToken',
            'Content-Type': 'application/json',
          },
        ),
      );

      if (response.statusCode == 201) {
        return response.data as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('API Catch Request failed: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>?> getSignedMapUrl(String jwtToken) async {
    final List<String> endpoints = [
      '$baseUrl/map/tile-url',
      'http://localhost:8000/api/v1/map/tile-url',
      'http://127.0.0.1:8000/api/v1/map/tile-url',
    ];

    for (final url in endpoints) {
      try {
        final options = Options(
          headers: jwtToken.isNotEmpty ? {'Authorization': 'Bearer $jwtToken'} : {},
        );
        final dio = Dio();
        if (!kIsWeb) {
          dio.options.connectTimeout = const Duration(seconds: 5);
          dio.options.receiveTimeout = const Duration(seconds: 5);
        }
        final response = await dio.get(
          url,
          options: options,
        );
        if (response.statusCode == 200) {
          debugPrint('[ApiClient] Successfully retrieved signed map style from $url');
          return response.data as Map<String, dynamic>;
        }
      } catch (e) {
        debugPrint('[ApiClient] API Map URL Request to $url failed: $e');
      }
    }
    return null;
  }

  /// Скачивает региональный PMTiles файл (5 км вокруг координат) для кэширования на устройстве.
  Future<bool> downloadMapRegion({
    required double lat,
    required double lon,
    required String savePath,
    required String jwtToken,
    double radiusKm = 5.0,
    void Function(int received, int total)? onProgress,
  }) async {
    try {
      final response = await _dio.download(
        '/map/region',
        savePath,
        queryParameters: {
          'lat': lat,
          'lon': lon,
          'radius_km': radiusKm,
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $jwtToken',
          },
          receiveTimeout: const Duration(seconds: 300),
        ),
        onReceiveProgress: onProgress,
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('API Download Map Region failed: $e');
      return false;
    }
  }
}
