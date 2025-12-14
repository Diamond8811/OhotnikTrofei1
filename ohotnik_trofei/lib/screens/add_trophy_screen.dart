import 'dart:math';
import 'package:flutter/material.dart';
import 'package:ohotnik_trofei/services/trophy_service.dart';
import 'package:ohotnik_trofei/services/location_service.dart';
import 'package:latlong2/latlong.dart';
import 'map_picker_screen.dart';

class AddTrophyScreen extends StatefulWidget {
  const AddTrophyScreen({super.key});

  @override
  State<AddTrophyScreen> createState() => _AddTrophyScreenState();
}

class _AddTrophyScreenState extends State<AddTrophyScreen> {
  final TrophyService _trophyService = TrophyService();
  final _formKey = GlobalKey<FormState>();
  final _notesController = TextEditingController();
  final _weightController = TextEditingController();
  final _locationController = TextEditingController();
  
  DateTime? _selectedDate;
  String? _selectedAnimalId;
  String? _selectedGender;
  String? _selectedAge;
  
  List<Map<String, dynamic>> _animals = [];
  bool _isLoadingAnimals = false;
  bool _isDisposed = false;
  
  // Координаты
  double? _latitude;
  double? _longitude;
  double? _locationAccuracy;
  bool _isGettingLocation = false;

  @override
  void initState() {
    super.initState();
    _loadAnimals();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _notesController.dispose();
    _weightController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _loadAnimals() async {
    // Проверяем, не удален ли уже виджет
    if (_isDisposed) return;
    
    _safeSetState(() => _isLoadingAnimals = true);
    try {
      _animals = await _trophyService.getAnimalSpecies();
    } catch (e) {
      debugPrint('Ошибка загрузки животных: $e');
    } finally {
      _safeSetState(() => _isLoadingAnimals = false);
    }
  }

  // Безопасный setState
  void _safeSetState(VoidCallback fn) {
    if (!_isDisposed && mounted) {
      setState(fn);
    }
  }

  Future<void> _saveTrophy() async {
    if (_formKey.currentState!.validate() && 
        _selectedDate != null && 
        _selectedAnimalId != null) {
      
      try {
        await _trophyService.addTrophy({
          'animal_id': _selectedAnimalId,
          'date': _selectedDate!.toIso8601String().split('T')[0],
          'place_name': _locationController.text,
          'latitude': _latitude,
          'longitude': _longitude,
          'weight': _weightController.text.isNotEmpty 
              ? double.tryParse(_weightController.text) 
              : null,
          'gender': _selectedGender,
          'age': _selectedAge,
          'notes': _notesController.text,
        });
        
        if (!_isDisposed && mounted) {
          Navigator.of(context).pop();
        }
      } catch (e) {
        if (!_isDisposed && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Ошибка при сохранении: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } else {
      // Показать ошибку
      String errorMessage = '';
      if (_selectedAnimalId == null) errorMessage = 'Выберите животное\n';
      if (_selectedDate == null) errorMessage += 'Выберите дату';
      
      if (!_isDisposed && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage.isNotEmpty ? errorMessage : 'Заполните обязательные поля'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF2E7D32),
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
            dialogTheme: const DialogThemeData(
              backgroundColor: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    
    if (picked != null && picked != _selectedDate) {
      _safeSetState(() => _selectedDate = picked);
    }
  }

  Future<void> _getCurrentLocation() async {
    _safeSetState(() => _isGettingLocation = true);
    
    try {
      final location = await LocationService.getLocationWithErrorHandling();
      
      if (location != null && location['success'] == true) {
        _safeSetState(() {
          _latitude = location['latitude'];
          _longitude = location['longitude'];
          _locationAccuracy = location['accuracy'];
          _isGettingLocation = false;
        });
        
        // Автоматически заполняем поле места, если оно пустое
        if (_locationController.text.isEmpty && mounted) {
          _locationController.text = 'Текущее местоположение';
        }
        
        if (!_isDisposed && mounted) {
          String accuracyText = '';
          if (_locationAccuracy != null) {
            accuracyText = ' (точность: ±${_locationAccuracy!.toStringAsFixed(0)}м)';
          }
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Координаты получены$accuracyText'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        _safeSetState(() => _isGettingLocation = false);
        
        if (!_isDisposed && mounted) {
          final errorMessage = location?['error'] ?? 'Неизвестная ошибка';
          final showSettings = location?['code'] == 'permission_or_service';
          
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Ошибка определения местоположения'),
              content: Text(errorMessage),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Отмена'),
                ),
                if (showSettings)
                  ElevatedButton(
                    onPressed: () async {
                      await LocationService.openLocationSettings();
                      Navigator.pop(context);
                    },
                    child: const Text('Открыть настройки'),
                  ),
              ],
            ),
          );
        }
      }
    } catch (e) {
      _safeSetState(() => _isGettingLocation = false);
      
      if (!_isDisposed && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка получения координат: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _clearLocation() {
    _safeSetState(() {
      _latitude = null;
      _longitude = null;
      _locationAccuracy = null;
    });
    
    if (_locationController.text == 'Текущее местоположение') {
      _locationController.clear();
    }
  }

  void _openLocationPicker() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Выбор местоположения'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.gps_fixed, color: Colors.blue),
                  title: const Text('Текущее местоположение'),
                  subtitle: const Text('Использовать GPS/сеть'),
                  onTap: () {
                    Navigator.pop(context, {'type': 'current'});
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.edit_location, color: Colors.green),
                  title: const Text('Ввести вручную'),
                  subtitle: const Text('Указать координаты'),
                  onTap: () {
                    Navigator.pop(context, {'type': 'manual'});
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.map, color: Colors.orange),
                  title: const Text('Выбрать на карте'),
                  subtitle: const Text('Указать на карте'),
                  onTap: () {
                    Navigator.pop(context, {'type': 'map'});
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Отмена'),
            ),
          ],
        );
      },
    );

    if (result != null) {
      final type = result['type'] as String?;
      switch (type) {
        case 'current':
          await _getCurrentLocation();
          break;
        case 'manual':
          _showManualCoordinatesDialog();
          break;
        case 'map':
          await _openMapPicker();
          break;
      }
    }
  }

  Future<void> _openMapPicker() async {
    LatLng? initialLocation;
    if (_latitude != null && _longitude != null) {
      initialLocation = LatLng(_latitude!, _longitude!);
    }
    
    final pickedLocation = await Navigator.push<LatLng?>(
      context,
      MaterialPageRoute(
        builder: (context) => MapPickerScreen(
          initialLocation: initialLocation,
        ),
      ),
    );
    
    if (pickedLocation != null && !_isDisposed && mounted) {
      _safeSetState(() {
        _latitude = pickedLocation.latitude;
        _longitude = pickedLocation.longitude;
        _locationAccuracy = null; // При выборе на карте точность неизвестна
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Место выбрано на карте'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void _showManualCoordinatesDialog() {
    final latController = TextEditingController(
      text: _latitude?.toStringAsFixed(6) ?? '',
    );
    final lngController = TextEditingController(
      text: _longitude?.toStringAsFixed(6) ?? '',
    );

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Ввод координат вручную'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: latController,
                    decoration: const InputDecoration(
                      labelText: 'Широта (например: 55.7558)',
                      prefixIcon: Icon(Icons.location_on),
                    ),
                    keyboardType: TextInputType.numberWithOptions(decimal: true),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: lngController,
                    decoration: const InputDecoration(
                      labelText: 'Долгота (например: 37.6173)',
                      prefixIcon: Icon(Icons.location_on),
                    ),
                    keyboardType: TextInputType.numberWithOptions(decimal: true),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Формат: десятичные градусы\nПример: 55.7558, 37.6173 (Москва)',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Отмена'),
            ),
            ElevatedButton(
              onPressed: () {
                final lat = double.tryParse(latController.text);
                final lng = double.tryParse(lngController.text);
                
                if (lat == null || lng == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Введите корректные числа'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }
                
                if (lat < -90 || lat > 90) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Широта должна быть от -90 до 90'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }
                
                if (lng < -180 || lng > 180) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Долгота должна быть от -180 до 180'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }
                
                _safeSetState(() {
                  _latitude = lat;
                  _longitude = lng;
                  _locationAccuracy = null;
                });
                
                Navigator.pop(context);
                
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Координаты установлены вручную'),
                    backgroundColor: Colors.green,
                  ),
                );
              },
              child: const Text('Сохранить'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Добавить трофей'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _saveTrophy,
            tooltip: 'Сохранить трофей',
          ),
        ],
      ),
      body: _isLoadingAnimals
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Вид животного
                    const Text(
                      'Вид животного *',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedAnimalId,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                        hintText: 'Выберите животное',
                      ),
                      items: _animals.map<DropdownMenuItem<String>>((animal) {
                        return DropdownMenuItem<String>(
                          value: animal['id'].toString(),
                          child: Row(
                            children: [
                              Text(animal['emoji'].toString()),
                              const SizedBox(width: 12),
                              Text(animal['name'].toString()),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        _safeSetState(() => _selectedAnimalId = value);
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Выберите животное';
                        }
                        return null;
                      },
                      isExpanded: true,
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // Дата
                    const Text(
                      'Дата охоты *',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () => _selectDate(context),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(12),
                          color: Colors.white,
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.calendar_today, color: _selectedDate != null ? const Color(0xFF2E7D32) : Colors.grey),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _selectedDate != null
                                    ? '${_selectedDate!.day}.${_selectedDate!.month}.${_selectedDate!.year}'
                                    : 'Выберите дату',
                                style: TextStyle(
                                  color: _selectedDate != null
                                      ? Colors.black
                                      : Colors.grey,
                                ),
                              ),
                            ),
                            if (_selectedDate != null)
                              IconButton(
                                icon: const Icon(Icons.clear, size: 16),
                                onPressed: () {
                                  _safeSetState(() => _selectedDate = null);
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // Место
                    const Text(
                      'Место охоты',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _locationController,
                      decoration: InputDecoration(
                        hintText: 'Например: Тверская область, Осташковский район',
                        prefixIcon: const Icon(Icons.location_on),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      maxLines: 2,
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Координаты
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Координаты',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Укажите место на карте для точной геометки трофея',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                    
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _isGettingLocation ? null : _openLocationPicker,
                            icon: _isGettingLocation
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.location_on),
                            label: Text(_isGettingLocation ? 'Получение...' : 'Указать координаты'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color.fromARGB(25, 33, 149, 243),
                              foregroundColor: Colors.blue,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        if (_latitude != null && _longitude != null)
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: IconButton(
                              icon: const Icon(Icons.clear, color: Colors.red),
                              onPressed: _clearLocation,
                              tooltip: 'Очистить координаты',
                            ),
                          ),
                      ],
                    ),
                    
                    if (_latitude != null && _longitude != null)
                      Container(
                        margin: const EdgeInsets.only(top: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color.fromARGB(20, 46, 125, 50),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color.fromARGB(50, 46, 125, 50)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.check_circle, color: Colors.green, size: 16),
                                const SizedBox(width: 8),
                                Text(
                                  'Координаты установлены',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFF2E7D32),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Широта: ${_latitude!.toStringAsFixed(6)}',
                              style: const TextStyle(fontSize: 13),
                            ),
                            Text(
                              'Долгота: ${_longitude!.toStringAsFixed(6)}',
                              style: const TextStyle(fontSize: 13),
                            ),
                            if (_locationAccuracy != null)
                              Text(
                                'Точность: ±${_locationAccuracy!.toStringAsFixed(0)} метров',
                                style: const TextStyle(fontSize: 12, color: Colors.grey),
                              ),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: _openMapPicker,
                              icon: const Icon(Icons.edit, size: 16),
                              label: const Text('Изменить на карте'),
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                              ),
                            ),
                          ],
                        ),
                      ),
                    
                    const SizedBox(height: 24),
                    
                    // Вес
                    const Text(
                      'Вес (кг)',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _weightController,
                      decoration: InputDecoration(
                        hintText: 'Например: 120.5',
                        prefixIcon: const Icon(Icons.scale),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      keyboardType: TextInputType.numberWithOptions(decimal: true),
                      validator: (value) {
                        if (value != null && value.isNotEmpty) {
                          final weight = double.tryParse(value);
                          if (weight == null) {
                            return 'Введите число';
                          }
                          if (weight <= 0) {
                            return 'Введите положительное число';
                          }
                          if (weight > 10000) {
                            return 'Введите реальный вес';
                          }
                        }
                        return null;
                      },
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // Пол и возраст
                    Row(
                      children: [
                        // Пол
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Пол',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                initialValue: _selectedGender,
                                decoration: InputDecoration(
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                                  hintText: 'Не выбрано',
                                ),
                                items: const [
                                  DropdownMenuItem<String>(value: 'male', child: Text('Самец')),
                                  DropdownMenuItem<String>(value: 'female', child: Text('Самка')),
                                  DropdownMenuItem<String>(value: 'unknown', child: Text('Неизвестно')),
                                ],
                                onChanged: (value) {
                                  _safeSetState(() => _selectedGender = value);
                                },
                              ),
                            ],
                          ),
                        ),
                        
                        const SizedBox(width: 16),
                        
                        // Возраст
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Возраст',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                initialValue: _selectedAge,
                                decoration: InputDecoration(
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                                  hintText: 'Не выбрано',
                                ),
                                items: const [
                                  DropdownMenuItem<String>(value: 'young', child: Text('Молодой')),
                                  DropdownMenuItem<String>(value: 'adult', child: Text('Взрослый')),
                                  DropdownMenuItem<String>(value: 'old', child: Text('Старый')),
                                  DropdownMenuItem<String>(value: 'unknown', child: Text('Неизвестно')),
                                ],
                                onChanged: (value) {
                                  _safeSetState(() => _selectedAge = value);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // Заметки
                    const Text(
                      'Заметки',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _notesController,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: 'Погода, снаряжение, история охоты, особенности...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignLabelWithHint: true,
                      ),
                    ),
                    
                    const SizedBox(height: 32),
                    
                    // Информация о заполненных полях
                    if (_selectedAnimalId != null || _selectedDate != null || _latitude != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color.fromARGB(20, 46, 125, 50),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.info, color: Color(0xFF2E7D32), size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Заполненные поля:',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFF2E7D32),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: [
                                      if (_selectedAnimalId != null)
                                        Chip(
                                          label: Text(
                                            _animals
                                                .firstWhere((a) => a['id'].toString() == _selectedAnimalId,
                                                    orElse: () => {'name': '...'})['name']
                                                .toString(),
                                          ),
                                          backgroundColor: const Color.fromARGB(30, 46, 125, 50),
                                          labelStyle: const TextStyle(fontSize: 11),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      if (_selectedDate != null)
                                        Chip(
                                          label: Text('Дата: ${_selectedDate!.day}.${_selectedDate!.month}.${_selectedDate!.year}'),
                                          backgroundColor: const Color.fromARGB(30, 46, 125, 50),
                                          labelStyle: const TextStyle(fontSize: 11),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      if (_latitude != null)
                                        Chip(
                                          label: const Text('Координаты'),
                                          backgroundColor: const Color.fromARGB(30, 46, 125, 50),
                                          labelStyle: const TextStyle(fontSize: 11),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    
                    const SizedBox(height: 24),
                    
                    // Кнопка сохранения
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _saveTrophy,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2E7D32),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 2,
                        ),
                        child: const Text(
                          'Сохранить трофей',
                          style: TextStyle(fontSize: 16),
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 20),
                    
                    // Подсказка
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey[200]!),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.lightbulb_outline, color: Colors.amber, size: 16),
                              const SizedBox(width: 8),
                              const Text(
                                'Совет:',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Укажите координаты для точного отображения трофея на карте. '
                            'Это поможет вести детальную статистику и анализировать места охоты.',
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
    );
  }
}