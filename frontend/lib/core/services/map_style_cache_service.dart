import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:game_catch/core/api_client.dart';
import 'package:game_catch/core/supabase_config.dart';

class MapStyleCacheService {
  static const String _cacheFileName = 'cached_map_style.json';
  static const String _coordsFileName = 'last_download_coords.json';
  static String? _inMemoryCachedStyle;
  static bool _isDownloadingRegion = false;

  static const Map<String, dynamic> _defaultStyleMap = {
    "version": 8,
    "name": "GameCatch Premium Obsidian & Copper",
    "pitch": 50.0,
    "glyphs": "https://demotiles.maplibre.org/font/{fontstack}/{range}.pbf",
    "sources": {
      "protomaps": {
        "type": "vector",
        "url": "pmtiles://https://my-game.b-cdn.net/20250120.pmtiles",
        "attribution": "© <a href='https://openstreetmap.org/copyright'>OpenStreetMap</a>"
      }
    },
    "layers": [
      {
        "id": "background",
        "type": "background",
        "paint": {"background-color": "#0A0B0E"}
      },
      {
        "id": "earth",
        "type": "fill",
        "source": "protomaps",
        "source-layer": "earth",
        "filter": ["==", r"$type", "Polygon"],
        "paint": {"fill-color": "#111217"}
      },
      {
        "id": "landuse",
        "type": "fill",
        "source": "protomaps",
        "source-layer": "landuse",
        "paint": {"fill-color": "#15181F"}
      },
      {
        "id": "water",
        "type": "fill",
        "source": "protomaps",
        "source-layer": "water",
        "filter": ["==", r"$type", "Polygon"],
        "paint": {
          "fill-color": "#0055FF",
          "fill-opacity": 0.95
        }
      },
      {
        "id": "water_stream",
        "type": "line",
        "source": "protomaps",
        "source-layer": "water",
        "minzoom": 14,
        "filter": ["in", "kind", "stream"],
        "paint": {
          "line-color": "#0077FF",
          "line-width": 1.5
        }
      },
      {
        "id": "water_river",
        "type": "line",
        "source": "protomaps",
        "source-layer": "water",
        "minzoom": 8,
        "filter": ["in", "kind", "river"],
        "paint": {
          "line-color": "#0077FF",
          "line-width": [
            "interpolate", ["exponential", 1.6], ["zoom"],
            9, 1.0,
            18, 12.0
          ]
        }
      },
      {
        "id": "roads_minor",
        "type": "line",
        "source": "protomaps",
        "source-layer": "roads",
        "filter": [
          "!",
          [
            "in",
            ["get", "class"],
            [
              "literal",
              ["highway", "motorway", "trunk", "primary", "secondary", "tertiary", "major"]
            ]
          ]
        ],
        "paint": {
          "line-color": "#C87D53",
          "line-opacity": 0.65,
          "line-width": [
            "interpolate", ["exponential", 1.5], ["zoom"],
            12, 0.6,
            15, 1.8,
            18, 4.0
          ]
        }
      },
      {
        "id": "roads_major_glow",
        "type": "line",
        "source": "protomaps",
        "source-layer": "roads",
        "filter": [
          "in",
          ["get", "class"],
          [
            "literal",
            ["highway", "motorway", "trunk", "primary", "secondary", "tertiary", "major"]
          ]
        ],
        "paint": {
          "line-color": "#00F2FF",
          "line-opacity": 0.25,
          "line-width": [
            "interpolate", ["exponential", 1.5], ["zoom"],
            10, 2.0,
            14, 5.5,
            18, 14.0
          ]
        }
      },
      {
        "id": "roads_major",
        "type": "line",
        "source": "protomaps",
        "source-layer": "roads",
        "filter": [
          "in",
          ["get", "class"],
          [
            "literal",
            ["highway", "motorway", "trunk", "primary", "secondary", "tertiary", "major"]
          ]
        ],
        "paint": {
          "line-color": "#38BDF8",
          "line-width": [
            "interpolate", ["exponential", 1.5], ["zoom"],
            10, 1.0,
            14, 2.5,
            18, 7.0
          ]
        }
      },
      {
        "id": "buildings_3d",
        "type": "fill-extrusion",
        "source": "protomaps",
        "source-layer": "buildings",
        "paint": {
          "fill-extrusion-color": "#1F222B",
          "fill-extrusion-height": [
            "interpolate", ["linear"], ["zoom"],
            12, 2,
            15, ["coalesce", ["get", "height"], ["get", "render_height"], 28]
          ],
          "fill-extrusion-base": 0,
          "fill-extrusion-opacity": 0.88
        }
      },
      {
        "id": "boundaries",
        "type": "line",
        "source": "protomaps",
        "source-layer": "boundaries",
        "paint": {
          "line-color": "#38BDF8",
          "line-opacity": 0.3,
          "line-width": 1.0,
          "line-dasharray": [2, 4]
        }
      },
      {
        "id": "water_label",
        "type": "symbol",
        "source": "protomaps",
        "source-layer": "water",
        "filter": ["has", "name"],
        "layout": {
          "text-field": ["get", "name"],
          "text-size": 11.0
        },
        "paint": {
          "text-color": "#38BDF8",
          "text-halo-color": "#0A0B0E",
          "text-halo-width": 1.5
        }
      },
      {
        "id": "roads_label",
        "type": "symbol",
        "source": "protomaps",
        "source-layer": "roads",
        "minzoom": 13,
        "filter": ["has", "name"],
        "layout": {
          "symbol-placement": "line",
          "text-field": ["get", "name"],
          "text-size": 11.0
        },
        "paint": {
          "text-color": "#94A3B8",
          "text-halo-color": "#0A0B0E",
          "text-halo-width": 1.0
        }
      },
      {
        "id": "places_label",
        "type": "symbol",
        "source": "protomaps",
        "source-layer": "places",
        "filter": ["has", "name"],
        "layout": {
          "text-field": ["get", "name"],
          "text-size": [
            "interpolate", ["linear"], ["zoom"],
            6, 11,
            14, 16
          ]
        },
        "paint": {
          "text-color": "#F1F5F9",
          "text-halo-color": "#0A0B0E",
          "text-halo-width": 2.0
        }
      }
    ]
  };

  /// Возвращает адаптированный гибридный стиль карты.
  /// Если локальный файл PMTiles существует, использует его для 0 мс локального рендеринга,
  /// а сетевой Bunny CDN URL — в качестве фонового источника для отдаленных плиток и отдаленного зума!
  static Future<String?> getLocalAdaptedStyle() async {
    try {
      if (kIsWeb) {
        return await getValidMapStyle() ?? jsonEncode(_defaultStyleMap);
      }

      final directory = await getApplicationDocumentsDirectory();
      final localPmtilesFile = File('${directory.path}/map_region.pmtiles');

      if (await localPmtilesFile.exists()) {
        final localUrl = 'pmtiles://${localPmtilesFile.uri.toString()}';

        Map<String, dynamic>? baseStyle;
        String? remoteCdnUrl;

        // 1. Пробуем получить закэшированный стиль с бэкенда с подписанной ссылкой CDN
        final cacheFile = File('${directory.path}/$_cacheFileName');
        if (await cacheFile.exists()) {
          try {
            final content = await cacheFile.readAsString();
            baseStyle = jsonDecode(content) as Map<String, dynamic>;
            final sources = baseStyle['sources'] as Map<String, dynamic>?;
            if (sources != null && sources['protomaps'] != null) {
              remoteCdnUrl = sources['protomaps']['url'] as String?;
            }
          } catch (_) {}
        }

        // 2. Если сетевого стиля в кэше нет или токен истек — запрашиваем свежий стиль с бэкенда
        if (remoteCdnUrl == null || !_isStyleValid(jsonEncode(baseStyle ?? {}))) {
          final freshStyleStr = await getValidMapStyle();
          if (freshStyleStr != null) {
            try {
              baseStyle = jsonDecode(freshStyleStr) as Map<String, dynamic>;
              final sources = baseStyle['sources'] as Map<String, dynamic>?;
              if (sources != null && sources['protomaps'] != null) {
                remoteCdnUrl = sources['protomaps']['url'] as String?;
              }
            } catch (_) {}
          }
        }

        baseStyle ??= Map<String, dynamic>.from(_defaultStyleMap);

        // 3. Формируем гибридный двойной стиль (локальный файл + фоновый CDN)
        final dualStyleMap = _buildDualSourceStyle(baseStyle, localUrl, remoteCdnUrl);
        final dualStyleStr = jsonEncode(dualStyleMap);
        debugPrint('[MapStyleCacheService] Created DUAL-SOURCE map style (local: $localUrl, remoteCDN: ${remoteCdnUrl != null})');
        return dualStyleStr;
      }

      // Если локального файла нет, запрашиваем подписанный стиль с CDN
      debugPrint('[MapStyleCacheService] Local PMTiles archive not found. Using REMOTE CDN PMTiles style');
      return await getValidMapStyle();
    } catch (e) {
      debugPrint('[MapStyleCacheService] Error adapting style: $e');
    }
    return jsonEncode(_defaultStyleMap);
  }

  /// Собирает карту с двумя источниками: локальным архивом (высший приоритет) и сетевым CDN (для внешних плиток)
  static Map<String, dynamic> _buildDualSourceStyle(
    Map<String, dynamic> baseStyleMap,
    String localFileUrl,
    String? remoteCdnUrl,
  ) {
    final Map<String, dynamic> result = Map<String, dynamic>.from(baseStyleMap);
    final Map<String, dynamic> sources = {};

    if (remoteCdnUrl != null && remoteCdnUrl.isNotEmpty) {
      sources['protomaps_remote'] = {
        'type': 'vector',
        'url': remoteCdnUrl,
        'attribution': "© <a href='https://openstreetmap.org/copyright'>OpenStreetMap</a>",
      };
    }

    sources['protomaps_local'] = {
      'type': 'vector',
      'url': localFileUrl,
      'attribution': "© <a href='https://openstreetmap.org/copyright'>OpenStreetMap</a>",
    };

    result['sources'] = sources;

    final originalLayers = (baseStyleMap['layers'] as List<dynamic>?) ?? [];
    final List<Map<String, dynamic>> newLayers = [];

    for (final rawLayer in originalLayers) {
      final layer = Map<String, dynamic>.from(rawLayer as Map);

      // Фоновый слой без источника (например, background)
      if (layer['type'] == 'background' || layer['source'] == null) {
        newLayers.add(layer);
        continue;
      }

      // 1. Добавляем удаленный слой CDN (рендер при отсутствии плиток в локальном архиве)
      if (remoteCdnUrl != null && remoteCdnUrl.isNotEmpty) {
        final remoteLayer = Map<String, dynamic>.from(layer);
        remoteLayer['id'] = '${layer['id']}_remote';
        remoteLayer['source'] = 'protomaps_remote';
        newLayers.add(remoteLayer);
      }

      // 2. Добавляем локальный слой (поверх удаленного для мгновенного 0мс рендеринга)
      final localLayer = Map<String, dynamic>.from(layer);
      localLayer['id'] = '${layer['id']}_local';
      localLayer['source'] = 'protomaps_local';
      newLayers.add(localLayer);
    }

    result['layers'] = newLayers;
    return result;
  }

  /// Возвращает закэшированный стиль карты с бэкенда (действует 24 часа).
  static Future<String?> getValidMapStyle() async {
    try {
      if (!kDebugMode && _inMemoryCachedStyle != null && _isStyleValid(_inMemoryCachedStyle!)) {
        return _inMemoryCachedStyle;
      }

      if (!kIsWeb) {
        final directory = await getApplicationDocumentsDirectory();
        final cacheFile = File('${directory.path}/$_cacheFileName');

        if (await cacheFile.exists()) {
          final content = await cacheFile.readAsString();
          if (_isStyleValid(content)) {
            _inMemoryCachedStyle = content;
            return content;
          }
        }
      }

      var session = SupabaseConfig.client.auth.currentSession;
      if (session != null && session.isExpired) {
        try {
          final refreshResponse = await SupabaseConfig.client.auth.refreshSession();
          session = refreshResponse.session;
        } catch (_) {}
      }

      final client = ApiClient();
      final result = await client.getSignedMapUrl(session?.accessToken ?? '');
      if (result != null && result['style_json'] != null) {
        final styleJson = Map<String, dynamic>.from(result['style_json']);
        final encodedStyle = jsonEncode(styleJson);

        if (!kIsWeb) {
          final directory = await getApplicationDocumentsDirectory();
          final cacheFile = File('${directory.path}/$_cacheFileName');
          await cacheFile.writeAsString(encodedStyle);
        }
        _inMemoryCachedStyle = encodedStyle;
        return encodedStyle;
      }
    } catch (e) {
      debugPrint('[MapStyleCacheService] Error resolving map style: $e');
    }

    if (!kIsWeb) {
      try {
        final directory = await getApplicationDocumentsDirectory();
        final cacheFile = File('${directory.path}/$_cacheFileName');
        if (await cacheFile.exists()) {
          final content = await cacheFile.readAsString();
          _inMemoryCachedStyle = content;
          return content;
        }
      } catch (_) {}
    }

    return jsonEncode(_defaultStyleMap);
  }

  /// Запускает фоновую загрузку региона карты (5 км вокруг игрока), если игрок сместился > 2 км.
  static Future<void> checkAndDownloadRegion(double lat, double lon) async {
    if (kIsWeb || _isDownloadingRegion) return;

    try {
      final directory = await getApplicationDocumentsDirectory();
      final coordsFile = File('${directory.path}/$_coordsFileName');
      final localPmtilesFile = File('${directory.path}/map_region.pmtiles');
      
      bool needsDownload = true;

      if (await coordsFile.exists() && await localPmtilesFile.exists()) {
        try {
          final coordsStr = await coordsFile.readAsString();
          final coords = jsonDecode(coordsStr) as Map<String, dynamic>;
          final double lastLat = (coords['lat'] as num).toDouble();
          final double lastLon = (coords['lon'] as num).toDouble();

          final double distance = _calculateDistanceKm(lat, lon, lastLat, lastLon);
          if (distance < 2.0) {
            needsDownload = false;
            debugPrint('[MapStyleCacheService] Player within current map region cache (distance=${distance.toStringAsFixed(2)} km). Skip download.');
          }
        } catch (_) {}
      }

      if (!needsDownload) return;

      _isDownloadingRegion = true;
      debugPrint('[MapStyleCacheService] Starting background download of regional map (lat=$lat, lon=$lon)...');

      var session = SupabaseConfig.client.auth.currentSession;
      if (session != null) {
        if (session.isExpired) {
          try {
            final refreshResponse = await SupabaseConfig.client.auth.refreshSession();
            session = refreshResponse.session;
          } catch (_) {}
        }

        if (session != null) {
          final client = ApiClient();
          // Скачиваем во временный файл во избежание повреждения текущего при обрыве сети
          final tempPath = '${directory.path}/map_region.pmtiles.tmp';
          final success = await client.downloadMapRegion(
            lat: lat,
            lon: lon,
            savePath: tempPath,
            jwtToken: session.accessToken,
            radiusKm: 5.0,
          );

          if (success) {
            final tempFile = File(tempPath);
            if (await tempFile.exists()) {
              await tempFile.rename(localPmtilesFile.path);
              await coordsFile.writeAsString(jsonEncode({'lat': lat, 'lon': lon}));
              debugPrint('[MapStyleCacheService] Regional map download completed and updated successfully!');
            }
          } else {
            debugPrint('[MapStyleCacheService] Regional map download failed.');
          }
        }
      }
    } catch (e) {
      debugPrint('[MapStyleCacheService] Error in regional download check: $e');
    } finally {
      _isDownloadingRegion = false;
    }
  }

  /// Проверяет валидность строки стиля карты.
  static bool _isStyleValid(String jsonStyleStr) {
    try {
      final styleMap = jsonDecode(jsonStyleStr) as Map<String, dynamic>;
      final sources = styleMap['sources'] as Map<String, dynamic>?;
      if (sources == null) return false;

      final protomaps = sources['protomaps'] as Map<String, dynamic>?;
      if (protomaps == null) return false;

      final urlStr = protomaps['url'] as String?;
      if (urlStr == null || urlStr.isEmpty) return false;

      // Если ссылка указывает на локальный PMTiles файл
      if (urlStr.startsWith('pmtiles://file://') || urlStr.contains('file:')) {
        return true;
      }

      final uri = Uri.parse(urlStr.replaceAll('pmtiles://', 'http://'));
      final tokenStr = uri.queryParameters['token'];
      final expiresStr = uri.queryParameters['expires'];

      if (tokenStr == null || expiresStr == null) return false;

      final int expiresSec = int.parse(expiresStr);
      final int currentSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;

      return (expiresSec - currentSec) > 3600;
    } catch (e) {
      return false;
    }
  }

  /// Формула Haversine для точного расчета расстояния между точками на сфере в км.
  static double _calculateDistanceKm(double lat1, double lon1, double lat2, double lon2) {
    const p = 0.017453292519943295; // math.pi / 180
    final a = 0.5 -
        math.cos((lat2 - lat1) * p) / 2 +
        math.cos(lat1 * p) * math.cos(lat2 * p) * (1 - math.cos((lon2 - lon1) * p)) / 2;
    return 12742 * math.asin(math.sqrt(a)); // 2 * R, R = 6371 km
  }
}
