import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/trophy_service.dart';
import 'edit_trophy_screen.dart';

class TrophyDetailScreen extends StatefulWidget {
  final String trophyId;
  
  const TrophyDetailScreen({
    super.key,
    required this.trophyId,
  });

  @override
  State<TrophyDetailScreen> createState() => _TrophyDetailScreenState();
}

class _TrophyDetailScreenState extends State<TrophyDetailScreen> {
  final TrophyService _trophyService = TrophyService();
  Map<String, dynamic>? _trophy;
  Map<String, dynamic>? _animal;
  bool _isLoading = true;
  bool _isDeleting = false;
  
  // Для защиты от вызова setState после dispose
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _loadTrophyDetails();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  Future<void> _loadTrophyDetails() async {
    _safeSetState(() => _isLoading = true);
    try {
      final response = await Supabase.instance.client
          .from('trophies')
          .select('*, animal_species(*)')
          .eq('id', widget.trophyId)
          .maybeSingle(); // Изменено с single() на maybeSingle()
      
      if (response != null) {
        _safeSetState(() {
          _trophy = response;
          _animal = _trophy?['animal_species'];
        });
      } else {
        // Если трофей не найден, покажем сообщение и вернемся назад
        if (!_isDisposed && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Трофей не найден'),
              backgroundColor: Colors.red,
            ),
          );
          Navigator.pop(context);
        }
      }
    } catch (e) {
      print('Ошибка загрузки трофея: $e');
      if (!_isDisposed && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка загрузки: $e'),
            backgroundColor: Colors.red,
          ),
        );
        Navigator.pop(context);
      }
    } finally {
      _safeSetState(() => _isLoading = false);
    }
  }

  Future<void> _deleteTrophy() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить трофей?'),
        content: const Text('Это действие нельзя отменить.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      _safeSetState(() => _isDeleting = true);
      try {
        await _trophyService.deleteTrophy(widget.trophyId);
        
        // Проверяем, не удален ли уже виджет
        if (!_isDisposed && mounted) {
          // Возвращаемся на предыдущий экран с результатом
          Navigator.pop(context, true);
        }
      } catch (e) {
        if (!_isDisposed && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Ошибка удаления: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } finally {
        _safeSetState(() => _isDeleting = false);
      }
    }
  }

  Widget _buildInfoRow(String label, String? value, {IconData? icon}) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, color: const Color(0xFF2E7D32), size: 20),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Детали трофея'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => EditTrophyScreen(
                    trophyId: widget.trophyId,
                  ),
                ),
              ).then((value) {
                if (!_isDisposed && mounted) {
                  _loadTrophyDetails();
                }
              });
            },
          ),
          IconButton(
            icon: _isDeleting
                ? const CircularProgressIndicator()
                : const Icon(Icons.delete),
            onPressed: _isDeleting ? null : _deleteTrophy,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _trophy == null
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline, size: 64, color: Colors.grey),
                      SizedBox(height: 16),
                      Text(
                        'Трофей не найден',
                        style: TextStyle(fontSize: 18, color: Colors.grey),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Возможно, он был удален',
                        style: TextStyle(fontSize: 14, color: Colors.grey),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Заголовок
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2E7D32).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            Text(
                              _animal?['emoji'] ?? '🐾',
                              style: const TextStyle(fontSize: 48),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _animal?['name'] ?? 'Неизвестно',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Основная информация
                      const Text(
                        'Основная информация',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),

                      _buildInfoRow(
                        'Дата охоты',
                        _formatDate(_trophy?['date']),
                        icon: Icons.calendar_today,
                      ),

                      _buildInfoRow(
                        'Место',
                        _trophy?['place_name'],
                        icon: Icons.location_on,
                      ),

                      // Координаты, если есть
                      if (_trophy?['latitude'] != null && _trophy?['longitude'] != null)
                        _buildInfoRow(
                          'Координаты',
                          '${_trophy?['latitude'].toStringAsFixed(6)}, ${_trophy?['longitude'].toStringAsFixed(6)}',
                          icon: Icons.gps_fixed,
                        ),

                      _buildInfoRow(
                        'Вес',
                        _trophy?['weight'] != null 
                            ? '${_trophy?['weight']} кг' 
                            : null,
                        icon: Icons.scale,
                      ),

                      _buildInfoRow(
                        'Пол',
                        _getGenderText(_trophy?['gender']),
                        icon: Icons.person,
                      ),

                      _buildInfoRow(
                        'Возраст',
                        _getAgeText(_trophy?['age']),
                        icon: Icons.timeline,
                      ),

                      const SizedBox(height: 24),

                      // Заметки
                      if (_trophy?['notes'] != null && 
                          (_trophy?['notes'] as String).isNotEmpty)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Заметки',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.grey[50],
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey[200]!),
                              ),
                              child: Text(
                                _trophy?['notes'] ?? '',
                                style: const TextStyle(fontSize: 16),
                              ),
                            ),
                          ],
                        ),

                      const SizedBox(height: 24),

                      // Информация о животном
                      if (_animal != null)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'О животном',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2E7D32).withOpacity(0.05),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (_animal?['description'] != null)
                                    Text(
                                      _animal?['description'],
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                  if (_animal?['hunting_season'] != null) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      'Сезон охоты: ${_animal?['hunting_season']}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: Color(0xFF2E7D32),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),

                      const SizedBox(height: 40),

                      // Дата добавления и обновления
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_trophy?['created_at'] != null)
                            Text(
                              'Добавлено: ${_formatDateTime(_trophy?['created_at'])}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          if (_trophy?['updated_at'] != null)
                            Text(
                              'Обновлено: ${_formatDateTime(_trophy?['updated_at'])}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
    );
  }

  // Вспомогательный метод для безопасного вызова setState
  void _safeSetState(VoidCallback fn) {
    if (!_isDisposed && mounted) {
      setState(fn);
    }
  }

  String _getGenderText(String? gender) {
    switch (gender) {
      case 'male': return 'Самец';
      case 'female': return 'Самка';
      case 'unknown': return 'Неизвестно';
      default: return 'Не указан';
    }
  }

  String _getAgeText(String? age) {
    switch (age) {
      case 'young': return 'Молодой';
      case 'adult': return 'Взрослый';
      case 'old': return 'Старый';
      case 'unknown': return 'Неизвестно';
      default: return 'Не указан';
    }
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Неизвестно';
    try {
      final date = DateTime.parse(dateString);
      return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
    } catch (e) {
      return dateString;
    }
  }

  String _formatDateTime(String? dateTimeString) {
    if (dateTimeString == null) return 'Неизвестно';
    try {
      final date = DateTime.parse(dateTimeString);
      return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateTimeString;
    }
  }
}