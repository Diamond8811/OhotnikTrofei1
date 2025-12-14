import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../services/trophy_service.dart';
import '../services/location_service.dart';
import 'trophy_detail_screen.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final TrophyService _trophyService = TrophyService();
  final MapController _mapController = MapController();
  List<Map<String, dynamic>> _trophies = [];
  List<Marker> _markers = [];
  bool _isLoading = true;
  Position? _currentPosition;
  bool _isGettingLocation = false;
  bool _locationServiceEnabled = false;
  StreamSubscription<Position>? _positionStreamSubscription;
  
  // Фильтры
  String? _selectedAnimalFilter;
  int? _selectedYearFilter;
  List<Map<String, dynamic>> _animals = [];
  List<int> _availableYears = [];

  // Статистика карты
  int _totalMarkers = 0;
  int _visibleMarkers = 0;

  @override
  void initState() {
    super.initState();
    _initializeMap();
  }

  @override
  void dispose() {
    _positionStreamSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initializeMap() async {
    await _checkLocationServices();
    await _loadData();
    _getCurrentLocation();
    _setupLocationStream();
  }

  Future<void> _checkLocationServices() async {
    final enabled = await LocationService.isLocationServiceEnabled();
    setState(() {
      _locationServiceEnabled = enabled;
    });
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final [trophiesResult, animalsResult] = await Future.wait([
        _trophyService.getUserTrophies(),
        _trophyService.getAnimalSpecies(),
      ]);

      setState(() {
        _trophies = trophiesResult.cast<Map<String, dynamic>>();
        _animals = animalsResult.cast<Map<String, dynamic>>();

        // Собираем уникальные годы
        final years = <int>{};
        for (final trophy in _trophies) {
          if (trophy['date'] != null) {
            try {
              final date = DateTime.parse(trophy['date'] as String);
              years.add(date.year);
            } catch (e) {
              // Игнорируем ошибки парсинга
            }
          }
        }
        _availableYears = years.toList()..sort((a, b) => b.compareTo(a));
      });

      _updateMarkers();
    } catch (e) {
      // Игнорируем ошибки загрузки
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isGettingLocation = true);
    
    final location = await LocationService.getLocationWithErrorHandling();
    
    if (location != null && location['success'] == true) {
      setState(() {
        _currentPosition = Position(
          latitude: location['latitude'],
          longitude: location['longitude'],
          timestamp: DateTime.fromMillisecondsSinceEpoch(location['timestamp'] ?? 0),
          accuracy: location['accuracy'],
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        );
      });
      
      // Центрируем карту на местоположении пользователя
      _mapController.move(
        LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
        14.0,
      );
    } else {
      // Если не удалось получить текущее местоположение, используем центр России
      _mapController.move(const LatLng(55.7558, 37.6173), 5.0);
      
      if (location != null && location['error'] != null) {
        _showLocationError(location['error'].toString());
      }
    }
    
    setState(() => _isGettingLocation = false);
  }

  void _setupLocationStream() {
    _positionStreamSubscription = LocationService.getLocationStream().listen(
      (position) {
        if (mounted) {
          setState(() {
            _currentPosition = position;
          });
        }
      },
      onError: (error) {
        // Игнорируем ошибки потока
      },
    );
  }

  void _updateMarkers() {
    final filteredTrophies = _getFilteredTrophies();
    final markers = <Marker>[];

    for (final trophy in filteredTrophies) {
      final lat = trophy['latitude'] as double?;
      final lng = trophy['longitude'] as double?;
      final animal = trophy['animal_species'] as Map<String, dynamic>?;

      if (lat == null || lng == null) continue;

      final marker = Marker(
        point: LatLng(lat, lng),
        width: 50,
        height: 50,
        child: GestureDetector(
          onTap: () {
            _showMarkerPopup(context, trophy);
          },
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: _getAnimalColor(animal?['id']),
                width: 3,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Center(
              child: Text(
                animal?['emoji'] ?? '🐾',
                style: const TextStyle(fontSize: 20),
              ),
            ),
          ),
        ),
      );

      markers.add(marker);
    }

    // Добавляем маркер текущего местоположения
    if (_currentPosition != null) {
      final userMarker = Marker(
        point: LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
        width: 40,
        height: 40,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.blue.withOpacity(0.8),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white,
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.blue.withOpacity(0.5),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: const Center(
            child: Icon(
              Icons.person_pin_circle,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
      );
      markers.add(userMarker);
    }

    setState(() {
      _markers = markers;
      _totalMarkers = _trophies.where((t) => t['latitude'] != null && t['longitude'] != null).length;
      _visibleMarkers = filteredTrophies.length;
    });
  }

  void _showMarkerPopup(BuildContext context, Map<String, dynamic> trophy) {
    final animal = trophy['animal_species'] as Map<String, dynamic>?;

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      animal?['emoji'] ?? '🐾',
                      style: const TextStyle(fontSize: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        animal?['name'] ?? 'Неизвестно',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (trophy['date'] != null) 
                  Text('📅 ${_formatDate(trophy['date'])}'),
                if (trophy['place_name'] != null)
                  Text('📍 ${trophy['place_name']}'),
                if (trophy['weight'] != null)
                  Text('⚖️ ${trophy['weight']} кг'),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => TrophyDetailScreen(
                            trophyId: trophy['id'].toString(),
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E7D32),
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Подробнее'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Color _getAnimalColor(dynamic animalId) {
    final colors = [
      Colors.red,
      Colors.green,
      Colors.blue,
      Colors.orange,
      Colors.purple,
      Colors.teal,
      Colors.pink,
      Colors.indigo,
    ];
    
    final id = animalId?.toString() ?? '0';
    final index = id.hashCode % colors.length;
    return colors[index];
  }

  List<Map<String, dynamic>> _getFilteredTrophies() {
    return _trophies.where((trophy) {
      // Фильтр по животному
      if (_selectedAnimalFilter != null) {
        final animal = trophy['animal_species'] as Map<String, dynamic>?;
        if (animal?['id'].toString() != _selectedAnimalFilter) {
          return false;
        }
      }

      // Фильтр по году
      if (_selectedYearFilter != null && trophy['date'] != null) {
        try {
          final date = DateTime.parse(trophy['date'] as String);
          if (date.year != _selectedYearFilter) {
            return false;
          }
        } catch (e) {
          return false;
        }
      }

      return trophy['latitude'] != null && trophy['longitude'] != null;
    }).toList();
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return '';
    try {
      final date = DateTime.parse(dateString);
      return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
    } catch (e) {
      return dateString;
    }
  }

  void _showFilterDialog() {
    String? tempAnimalFilter = _selectedAnimalFilter;
    int? tempYearFilter = _selectedYearFilter;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Фильтры карты'),
              content: SingleChildScrollView(
                child: SizedBox(
                  width: double.maxFinite,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Фильтр по животному
                      const Text(
                        'Вид животного:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      DropdownButton<String>(
                        value: tempAnimalFilter,
                        isExpanded: true,
                        hint: const Text('Все животные'),
                        items: [
                          const DropdownMenuItem<String>(
                            value: null,
                            child: Text('Все животные'),
                          ),
                          ..._animals.map((animal) {
                            return DropdownMenuItem<String>(
                              value: animal['id'].toString(),
                              child: Row(
                                children: [
                                  Text(animal['emoji'].toString()),
                                  const SizedBox(width: 8),
                                  Text(animal['name'].toString()),
                                ],
                              ),
                            );
                          }),
                        ],
                        onChanged: (value) {
                          setState(() {
                            tempAnimalFilter = value;
                          });
                        },
                      ),

                      const SizedBox(height: 16),

                      // Фильтр по году
                      const Text(
                        'Год:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      DropdownButton<int>(
                        value: tempYearFilter,
                        isExpanded: true,
                        hint: const Text('Все годы'),
                        items: [
                          const DropdownMenuItem<int>(
                            value: null,
                            child: Text('Все годы'),
                          ),
                          ..._availableYears.map((year) {
                            return DropdownMenuItem<int>(
                              value: year,
                              child: Text(year.toString()),
                            );
                          }),
                        ],
                        onChanged: (value) {
                          setState(() {
                            tempYearFilter = value;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    setState(() {
                      _selectedAnimalFilter = null;
                      _selectedYearFilter = null;
                    });
                    _updateMarkers();
                  },
                  child: const Text('Сбросить'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    setState(() {
                      _selectedAnimalFilter = tempAnimalFilter;
                      _selectedYearFilter = tempYearFilter;
                    });
                    _updateMarkers();
                  },
                  child: const Text('Применить'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showLocationError(String error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Ошибка определения местоположения: $error'),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _centerToUserLocation() {
    if (_currentPosition != null) {
      _mapController.move(
        LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
        14.0,
      );
    } else {
      _getCurrentLocation();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Карта трофеев'),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _showFilterDialog,
            tooltip: 'Фильтры',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadData,
            tooltip: 'Обновить',
          ),
          // Кнопка настроек удалена
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: const LatLng(55.7558, 37.6173),
                    initialZoom: 5.0,
                    maxZoom: 18.0,
                    minZoom: 3.0,
                    onMapReady: () {
                      if (_currentPosition != null) {
                        _mapController.move(
                          LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
                          14.0,
                        );
                      }
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.ohotnik.trofei',
                    ),
                    MarkerLayer(
                      markers: _markers,
                    ),
                  ],
                ),

                // Кнопка центрирования на местоположении
                Positioned(
                  bottom: 100,
                  right: 16,
                  child: FloatingActionButton(
                    onPressed: _centerToUserLocation,
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.blue,
                    child: _isGettingLocation
                        ? const CircularProgressIndicator(strokeWidth: 2)
                        : const Icon(Icons.my_location),
                  ),
                ),

                // Панель статистики
                Positioned(
                  bottom: 16,
                  left: 16,
                  right: 16,
                  child: Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Трофеи на карте: $_visibleMarkers из $_totalMarkers',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              if (!_locationServiceEnabled)
                                IconButton(
                                  icon: const Icon(Icons.location_off, size: 18),
                                  onPressed: () {
                                    _showLocationSettingsDialog();
                                  },
                                  tooltip: 'Служба местоположения отключена',
                                ),
                            ],
                          ),
                          if (_selectedAnimalFilter != null || _selectedYearFilter != null)
                            Text(
                              'Фильтры: ${_selectedAnimalFilter != null ? 'Выбран вид' : ''} ${_selectedYearFilter != null ? 'Год $_selectedYearFilter' : ''}',
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            ),
                          if (_currentPosition != null)
                            Text(
                              'Ваше местоположение: ${_currentPosition!.latitude.toStringAsFixed(4)}, ${_currentPosition!.longitude.toStringAsFixed(4)}',
                              style: const TextStyle(
                                color: Colors.blue,
                                fontSize: 10,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Индикатор загрузки при определении местоположения
                if (_isGettingLocation)
                  const Positioned(
                    top: 16,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Card(
                        child: Padding(
                          padding: EdgeInsets.all(8),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                              SizedBox(width: 8),
                              Text('Определение местоположения...'),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  void _showLocationSettingsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Служба местоположения отключена'),
        content: const Text(
          'Для работы карты и определения вашего местоположения включите службу местоположения в настройках устройства.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Позже'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              // Показываем инструкции по включению
              _showLocationInstructions();
            },
            child: const Text('Как включить?'),
          ),
        ],
      ),
    );
  }

  void _showLocationInstructions() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Как включить службу местоположения'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Для включения службы местоположения:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text('1. Откройте "Настройки" на вашем устройстве'),
              Text('2. Перейдите в "Местоположение" или "Конфиденциальность"'),
              Text('3. Включите переключатель "Местоположение"'),
              Text('4. Убедитесь, что для приложения "ОхотникТрофей" разрешен доступ'),
              SizedBox(height: 16),
              Text(
                'Примечание: точность местоположения зависит от настроек вашего устройства.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Понятно'),
          ),
        ],
      ),
    );
  }
}