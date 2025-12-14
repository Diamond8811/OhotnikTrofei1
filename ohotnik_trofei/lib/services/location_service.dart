import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class LocationService {
  // Проверка и запрос разрешений на доступ к геолокации
  static Future<bool> checkAndRequestLocationPermission() async {
    final status = await Permission.location.status;
    
    if (status.isGranted) {
      return true;
    } else if (status.isDenied) {
      final result = await Permission.location.request();
      return result.isGranted;
    } else if (status.isPermanentlyDenied) {
      // Пользователь навсегда запретил доступ - нужно показать инструкции
      return false;
    }
    
    return false;
  }

  // Получение текущего местоположения
  static Future<Position?> getCurrentLocation() async {
    try {
      final hasPermission = await checkAndRequestLocationPermission();
      
      if (!hasPermission) {
        return null;
      }

      // Проверяем включена ли служба геолокации
      final isServiceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!isServiceEnabled) {
        return null;
      }

      // Получаем текущее местоположение
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
      );

      return position;
    } catch (e) {
      return null;
    }
  }

  // Получение местоположения с обработкой ошибок
  static Future<Map<String, dynamic>?> getLocationWithErrorHandling() async {
    try {
      final position = await getCurrentLocation();
      
      if (position == null) {
        return {
          'success': false,
          'error': 'Не удалось получить местоположение',
          'code': 'permission_or_service',
        };
      }

      return {
        'success': true,
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy': position.accuracy,
        'timestamp': position.timestamp?.millisecondsSinceEpoch,
      };
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
        'code': 'exception',
      };
    }
  }

  // Проверка доступности служб геолокации
  static Future<bool> isLocationServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  // Открыть настройки местоположения
  static Future<void> openLocationSettings() async {
    await Geolocator.openLocationSettings();
  }

  // Получение расстояния между двумя точками в метрах
  static double calculateDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    return Geolocator.distanceBetween(lat1, lon1, lat2, lon2);
  }

  // Подписка на изменения местоположения
  static Stream<Position> getLocationStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10, // метров
      ),
    );
  }
}