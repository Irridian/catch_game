import 'dart:math' as math;
import 'package:maplibre/maplibre.dart' show Geographic;

class HexUtils {
  static const double hexSize = 0.001; // ~111m radius

  // Convert Lat/Lon to axial (q, r)
  static MapEntry<int, int> latLonToHex(double lat, double lon) {
    final double latRad = lat * math.pi / 180.0;
    double cosLat = math.cos(latRad);
    if (cosLat < 0.01) cosLat = 0.01;

    final double x = lon * cosLat;
    final double y = lat;

    final double q = (math.sqrt(3.0) / 3.0 * x - 1.0 / 3.0 * y) / hexSize;
    final double r = (2.0 / 3.0 * y) / hexSize;

    return hexRound(q, r);
  }

  // Round double axial coordinates to nearest integer hex coordinates
  static MapEntry<int, int> hexRound(double q, double r) {
    final double x = q;
    final double z = r;
    final double y = -x - z;

    int rx = x.round();
    int rz = z.round();
    int ry = y.round();

    final double xDiff = (rx - x).abs();
    final double zDiff = (rz - z).abs();
    final double yDiff = (ry - y).abs();

    if (xDiff > yDiff && xDiff > zDiff) {
      rx = -ry - rz;
    } else if (yDiff > zDiff) {
      ry = -rx - rz;
    } else {
      rz = -rx - ry;
    }

    return MapEntry<int, int>(rx, rz);
  }

  // Convert axial (q, r) back to center Lat/Lon
  static Geographic hexToLatLon(int q, int r) {
    final double y = hexSize * 1.5 * r;
    final double x = hexSize * (math.sqrt(3.0) * q + math.sqrt(3.0) / 2.0 * r);

    final double lat = y;
    final double latRad = lat * math.pi / 180.0;
    double cosLat = math.cos(latRad);
    if (cosLat < 0.01) cosLat = 0.01;

    final double lon = x / cosLat;
    return Geographic(lon: lon, lat: lat);
  }

  // Get hex distance between two cells
  static int hexDistance(int q1, int r1, int q2, int r2) {
    return ((q1 - q2).abs() + (q1 + r1 - q2 - r2).abs() + (r1 - r2).abs()) ~/ 2;
  }

  // Get vertices of a pointy-topped hexagon by axial coordinates (q, r)
  static List<Geographic> getHexVerticesByAxial(int q, int r) {
    List<Geographic> vertices = [];
    
    final double centerY = hexSize * 1.5 * r;
    final double centerX = hexSize * (math.sqrt(3.0) * q + math.sqrt(3.0) / 2.0 * r);

    for (int i = 0; i < 6; i++) {
      final double angleRad = (60.0 * i + 30.0) * math.pi / 180.0;
      // 1.002 multiplier eliminates sub-pixel anti-aliasing hairline gaps between adjacent hex fills
      final double vx = centerX + hexSize * 1.002 * math.cos(angleRad);
      final double vy = centerY + hexSize * 1.002 * math.sin(angleRad);

      final double vLat = vy;
      final double vLatRad = vLat * math.pi / 180.0;
      double vCosLat = math.cos(vLatRad);
      if (vCosLat < 0.01) vCosLat = 0.01;

      final double vLon = vx / vCosLat;
      vertices.add(Geographic(lon: vLon, lat: vLat));
    }
    // Close the polygon
    vertices.add(vertices.first);
    return vertices;
  }

  // Get vertices of a pointy-topped hexagon by center Lat/Lon
  static List<Geographic> getHexVertices(double lat, double lon) {
    final hex = latLonToHex(lat, lon);
    return getHexVerticesByAxial(hex.key, hex.value);
  }
}
