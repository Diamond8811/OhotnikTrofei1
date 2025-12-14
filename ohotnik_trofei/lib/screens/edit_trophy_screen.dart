import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/trophy_service.dart';

class EditTrophyScreen extends StatefulWidget {
  final String trophyId;
  
  const EditTrophyScreen({
    super.key,
    required this.trophyId,
  });

  @override
  State<EditTrophyScreen> createState() => _EditTrophyScreenState();
}

class _EditTrophyScreenState extends State<EditTrophyScreen> {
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
  Map<String, dynamic>? _originalTrophy;
  bool _isLoading = true;
  
  // Для защиты от вызова setState после dispose
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _notesController.dispose();
    _weightController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    _safeSetState(() => _isLoading = true);
    try {
      final [animalsResult, trophyResult] = await Future.wait([
        _trophyService.getAnimalSpecies(),
        _loadTrophyDetails(),
      ]);
      
      _safeSetState(() {
        _animals = (animalsResult as List).cast<Map<String, dynamic>>();
        _originalTrophy = trophyResult as Map<String, dynamic>?;
      });
      
      if (_originalTrophy != null) {
        _selectedAnimalId = _originalTrophy!['animal_id']?.toString();
        if (_originalTrophy!['date'] != null) {
          try {
            _selectedDate = DateTime.parse(_originalTrophy!['date'] as String);
          } catch (e) {
            print('Ошибка парсинга даты: $e');
          }
        }
        _locationController.text = _originalTrophy!['place_name']?.toString() ?? '';
        _weightController.text = _originalTrophy!['weight']?.toString() ?? '';
        _selectedGender = _originalTrophy!['gender']?.toString();
        _selectedAge = _originalTrophy!['age']?.toString();
        _notesController.text = _originalTrophy!['notes']?.toString() ?? '';
      }
    } catch (e) {
      print('Ошибка загрузки: $e');
    } finally {
      _safeSetState(() => _isLoading = false);
    }
  }

  Future<Map<String, dynamic>?> _loadTrophyDetails() async {
    try {
      final response = await Supabase.instance.client
          .from('trophies')
          .select()
          .eq('id', widget.trophyId)
          .maybeSingle();
      
      return response as Map<String, dynamic>?;
    } catch (e) {
      print('Ошибка загрузки трофея: $e');
      return null;
    }
  }

  Future<void> _saveChanges() async {
    if (_formKey.currentState!.validate() && 
        _selectedDate != null && 
        _selectedAnimalId != null) {
      
      try {
        await Supabase.instance.client
            .from('trophies')
            .update({
              'animal_id': _selectedAnimalId,
              'date': _selectedDate!.toIso8601String().split('T')[0],
              'place_name': _locationController.text,
              'weight': _weightController.text.isNotEmpty 
                  ? double.tryParse(_weightController.text) 
                  : null,
              'gender': _selectedGender,
              'age': _selectedAge,
              'notes': _notesController.text,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', widget.trophyId);
        
        // Проверяем, не удален ли уже виджет
        if (!_isDisposed && mounted) {
          Navigator.pop(context);
          Navigator.pop(context);
        }
      } catch (e) {
        if (!_isDisposed && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Ошибка сохранения: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    
    if (picked != null && picked != _selectedDate) {
      _safeSetState(() => _selectedDate = picked);
    }
  }

  // Вспомогательный метод для безопасного вызова setState
  void _safeSetState(VoidCallback fn) {
    if (!_isDisposed && mounted) {
      setState(fn);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Редактировать трофей'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _saveChanges,
          ),
        ],
      ),
      body: _isLoading || _originalTrophy == null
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
                      value: _selectedAnimalId,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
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
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today, color: Colors.grey),
                            const SizedBox(width: 12),
                            Text(
                              _selectedDate != null
                                  ? '${_selectedDate!.day}.${_selectedDate!.month}.${_selectedDate!.year}'
                                  : 'Выберите дату',
                              style: TextStyle(
                                color: _selectedDate != null
                                    ? Colors.black
                                    : Colors.grey,
                              ),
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
                        hintText: 'Например: Тверская область',
                        prefixIcon: const Icon(Icons.location_on),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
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
                      keyboardType: TextInputType.number,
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
                                value: _selectedGender,
                                decoration: InputDecoration(
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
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
                                value: _selectedAge,
                                decoration: InputDecoration(
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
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
                        hintText: 'Погода, снаряжение, история охоты...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 32),
                    
                    // Кнопка сохранения
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _saveChanges,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2E7D32),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Сохранить изменения',
                          style: TextStyle(fontSize: 16),
                        ),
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