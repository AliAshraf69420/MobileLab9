import 'dart:async';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

// Opens the camera (a file chooser in desktop browsers).
// Returns null if the user cancels.
Future<XFile?> takePhoto() async {
  final picker = ImagePicker();
  return picker.pickImage(source: ImageSource.camera);
}

// Throws a message if we are not allowed to read the location.
Future<void> checkLocationPermission() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw 'Location is turned off';
  }

  var perm = await Geolocator.checkPermission();
  if (perm == LocationPermission.denied) {
    perm = await Geolocator.requestPermission();
  }
  if (perm == LocationPermission.denied) {
    throw 'Location permission denied';
  }
  if (perm == LocationPermission.deniedForever) {
    throw 'Location permission denied. Enable it from the phone settings';
  }
}

// One position reading.
Future<Position> getLocation() async {
  await checkLocationPermission();
  return Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(timeLimit: Duration(seconds: 20)),
  );
}

// A new position every time the phone moves 10 meters.
Stream<Position> trackLocation() {
  return Geolocator.getPositionStream(
    locationSettings: const LocationSettings(distanceFilter: 10),
  );
}

double metersBetween(Position a, Position b) {
  return Geolocator.distanceBetween(
      a.latitude, a.longitude, b.latitude, b.longitude);
}

String errorMessage(Object error) {
  if (error is String) return error;
  if (error is TimeoutException) return 'Could not get the location in time';
  if (error is PositionUpdateException) return 'Location signal lost';
  if (error is PlatformException && error.code == 'camera_access_denied') {
    return 'Camera permission denied';
  }
  return 'Something went wrong: $error';
}
