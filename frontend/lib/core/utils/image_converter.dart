import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_object_detection/google_mlkit_object_detection.dart';

class ImageConverter {
  static InputImage? convertCameraImage(
    CameraImage image,
    CameraDescription camera,
  ) {
    try {
      final imageRotation = InputImageRotationValue.fromRawValue(
        camera.sensorOrientation,
      );
      if (imageRotation == null) return null;

      final inputImageFormat = InputImageFormatValue.fromRawValue(
        image.format.raw as int,
      );
      if (inputImageFormat == null) return null;

      // Если в кадре нет плоскостей, выходим
      if (image.planes.isEmpty) return null;
      
      final plane = image.planes.first;

      return InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: imageRotation,
          format: inputImageFormat,
          bytesPerRow: plane.bytesPerRow,
        ),
      );
    } catch (e) {
      return null;
    }
  }
}
