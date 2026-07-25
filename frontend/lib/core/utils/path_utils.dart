import 'dart:math';
import 'package:maplibre/maplibre.dart';

/// Utility class for GPS path filtering, simplification, and curve smoothing.
class PathUtils {
  /// Applies a 2-stage smoothing pipeline:
  /// 1. Ramer-Douglas-Peucker (RDP) algorithm to remove high-frequency GPS noise.
  /// 2. Chaikin's Corner Cutting algorithm to curve sharp corners into smooth paths.
  static List<Geographic> smoothPath(
    List<Geographic> points, {
    double rdpToleranceMeters = 2.0,
    int chaikinIterations = 2,
  }) {
    if (points.length <= 2) return List.from(points);

    // Stage 1: Ramer-Douglas-Peucker simplification
    final simplified = _simplifyRDP(points, rdpToleranceMeters);
    if (simplified.length <= 2) return simplified;

    // Stage 2: Chaikin's corner cutting algorithm
    List<Geographic> smoothed = simplified;
    for (int i = 0; i < chaikinIterations; i++) {
      smoothed = _applyChaikin(smoothed);
    }

    return smoothed;
  }

  /// In-flight Exponential Moving Average (EMA) for single new GPS points.
  /// Smoothes out sudden lateral GPS jumps while walking.
  static Geographic smoothNewPoint(Geographic lastPoint, Geographic newPoint, {double alpha = 0.45}) {
    final lat = alpha * newPoint.lat + (1 - alpha) * lastPoint.lat;
    final lon = alpha * newPoint.lon + (1 - alpha) * lastPoint.lon;
    return Geographic(lat: lat, lon: lon);
  }

  /// Ramer-Douglas-Peucker algorithm implementation in meters (haversine / perpendicular dist).
  static List<Geographic> _simplifyRDP(List<Geographic> points, double epsilonMeters) {
    if (points.length < 3) return points;

    double maxDistance = 0.0;
    int index = 0;

    final start = points.first;
    final end = points.last;

    for (int i = 1; i < points.length - 1; i++) {
      final distance = _perpendicularDistanceMeters(points[i], start, end);
      if (distance > maxDistance) {
        maxDistance = distance;
        index = i;
      }
    }

    if (maxDistance > epsilonMeters) {
      final recursiveResult1 = _simplifyRDP(points.sublist(0, index + 1), epsilonMeters);
      final recursiveResult2 = _simplifyRDP(points.sublist(index), epsilonMeters);

      return [
        ...recursiveResult1.sublist(0, recursiveResult1.length - 1),
        ...recursiveResult2,
      ];
    } else {
      return [start, end];
    }
  }

  /// Chaikin's corner cutting algorithm for smooth curve generation.
  static List<Geographic> _applyChaikin(List<Geographic> points) {
    if (points.length < 3) return points;

    final List<Geographic> result = [points.first];

    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];

      // Q = 0.75 * P0 + 0.25 * P1
      final qLat = 0.75 * p0.lat + 0.25 * p1.lat;
      final qLon = 0.75 * p0.lon + 0.25 * p1.lon;

      // R = 0.25 * P0 + 0.75 * P1
      final rLat = 0.25 * p0.lat + 0.75 * p1.lat;
      final rLon = 0.25 * p0.lon + 0.75 * p1.lon;

      result.add(Geographic(lat: qLat, lon: qLon));
      result.add(Geographic(lat: rLat, lon: rLon));
    }

    result.add(points.last);
    return result;
  }

  /// Calculates perpendicular distance from point P to line segment (A-B) in meters.
  static double _perpendicularDistanceMeters(Geographic p, Geographic a, Geographic b) {
    final x = p.lon;
    final y = p.lat;
    final x1 = a.lon;
    final y1 = a.lat;
    final x2 = b.lon;
    final y2 = b.lat;

    final dx = x2 - x1;
    final dy = y2 - y1;

    if (dx == 0 && dy == 0) {
      return _haversineMeters(p.lat, p.lon, a.lat, a.lon);
    }

    final t = ((x - x1) * dx + (y - y1) * dy) / (dx * dx + dy * dy);

    if (t < 0) {
      return _haversineMeters(p.lat, p.lon, a.lat, a.lon);
    } else if (t > 1) {
      return _haversineMeters(p.lat, p.lon, b.lat, b.lon);
    }

    final projX = x1 + t * dx;
    final projY = y1 + t * dy;

    return _haversineMeters(p.lat, p.lon, projY, projX);
  }

  /// Standard Haversine distance in meters.
  static double _haversineMeters(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371000.0;
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);

    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) * cos(_toRadians(lat2)) * sin(dLon / 2) * sin(dLon / 2);

    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return r * c;
  }

  static double _toRadians(double degree) => degree * pi / 180.0;
}
