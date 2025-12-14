import 'dart:math';
import 'package:flutter/material.dart';
import 'package:ohotnik_trofei/services/trophy_service.dart';
import 'package:ohotnik_trofei/screens/trophy_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TrophyService _trophyService = TrophyService();
  List<Map<String, dynamic>> _trophies = [];
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _animals = [];
  bool _isLoading = true;
  bool _isDisposed = false;
  
  // Для поиска и фильтрации
  String _searchQuery = '';
  String? _selectedAnimalFilter;
  String? _sortBy;
  bool _sortAscending = true;
  bool _showSearch = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  Future<void> _loadData() async {
    // Проверяем, не удален ли уже виджет
    if (_isDisposed) return;
    
    _safeSetState(() => _isLoading = true);
    try {
      final trophiesResult = await _trophyService.getUserTrophies();
      final statsResult = await _trophyService.getTrophyStats();
      final animalsResult = await _trophyService.getAnimalSpecies();
      
      _safeSetState(() {
        _trophies = trophiesResult.cast<Map<String, dynamic>>();
        _stats = statsResult.cast<String, dynamic>();
        _animals = animalsResult.cast<Map<String, dynamic>>();
      });
    } catch (e) {
      debugPrint('Ошибка загрузки данных: $e');
    } finally {
      _safeSetState(() => _isLoading = false);
    }
  }

  // Безопасный setState
  void _safeSetState(VoidCallback fn) {
    if (!_isDisposed && mounted) {
      setState(fn);
    }
  }

  List<Map<String, dynamic>> _getFilteredAndSortedTrophies() {
    List<Map<String, dynamic>> result = List.from(_trophies);
    
    // Применяем поиск
    if (_searchQuery.isNotEmpty) {
      result = result.where((trophy) {
        final animal = trophy['animal_species'] as Map<String, dynamic>?;
        final animalName = animal?['name'] ?? '';
        final place = trophy['place_name'] ?? '';
        final notes = trophy['notes'] ?? '';
        
        final query = _searchQuery.toLowerCase();
        return animalName.toLowerCase().contains(query) ||
            place.toLowerCase().contains(query) ||
            notes.toLowerCase().contains(query);
      }).toList();
    }
    
    // Фильтр по животному
    if (_selectedAnimalFilter != null) {
      result = result.where((trophy) {
        final animal = trophy['animal_species'] as Map<String, dynamic>?;
        return animal?['id'].toString() == _selectedAnimalFilter;
      }).toList();
    }
    
    // Сортировка
    if (_sortBy != null) {
      result.sort((a, b) {
        dynamic aValue;
        dynamic bValue;
        
        switch (_sortBy) {
          case 'date':
            try {
              aValue = a['date'] != null ? DateTime.parse(a['date'] as String) : DateTime(0);
              bValue = b['date'] != null ? DateTime.parse(b['date'] as String) : DateTime(0);
            } catch (e) {
              aValue = DateTime(0);
              bValue = DateTime(0);
            }
            break;
          case 'weight':
            aValue = a['weight'] ?? 0;
            bValue = b['weight'] ?? 0;
            break;
          case 'animal':
            final animalA = a['animal_species'] as Map<String, dynamic>?;
            final animalB = b['animal_species'] as Map<String, dynamic>?;
            aValue = animalA?['name'] ?? '';
            bValue = animalB?['name'] ?? '';
            break;
          default:
            return 0;
        }
        
        final comparison = _compareValues(aValue, bValue);
        return _sortAscending ? comparison : -comparison;
      });
    }
    
    return result;
  }

  int _compareValues(dynamic a, dynamic b) {
    if (a is DateTime && b is DateTime) {
      return a.compareTo(b);
    } else if (a is num && b is num) {
      return a.compareTo(b);
    } else if (a is String && b is String) {
      return a.compareTo(b);
    }
    return 0;
  }

  void _showFilterDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Фильтр трофеев'),
          content: SizedBox(
            width: double.maxFinite,
            child: DropdownButton<String>(
              isExpanded: true,
              value: _selectedAnimalFilter,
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
                setState(() => _selectedAnimalFilter = value);
                Navigator.pop(context);
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                setState(() => _selectedAnimalFilter = null);
                Navigator.pop(context);
              },
              child: const Text('Сбросить'),
            ),
          ],
        );
      },
    );
  }

  void _showSortDialog(BuildContext context) {
    String? tempSortBy = _sortBy;
    bool tempSortAscending = _sortAscending;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Сортировка'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: Radio<String>(
                      value: 'date',
                      groupValue: tempSortBy,
                      onChanged: (value) {
                        setState(() {
                          tempSortBy = value;
                        });
                      },
                    ),
                    title: const Text('По дате'),
                    trailing: tempSortBy == 'date'
                        ? Icon(tempSortAscending ? Icons.arrow_upward : Icons.arrow_downward)
                        : null,
                    onTap: () {
                      setState(() {
                        if (tempSortBy == 'date') {
                          tempSortAscending = !tempSortAscending;
                        } else {
                          tempSortBy = 'date';
                          tempSortAscending = false;
                        }
                      });
                    },
                  ),
                  ListTile(
                    leading: Radio<String>(
                      value: 'weight',
                      groupValue: tempSortBy,
                      onChanged: (value) {
                        setState(() {
                          tempSortBy = value;
                        });
                      },
                    ),
                    title: const Text('По весу'),
                    trailing: tempSortBy == 'weight'
                        ? Icon(tempSortAscending ? Icons.arrow_upward : Icons.arrow_downward)
                        : null,
                    onTap: () {
                      setState(() {
                        if (tempSortBy == 'weight') {
                          tempSortAscending = !tempSortAscending;
                        } else {
                          tempSortBy = 'weight';
                          tempSortAscending = false;
                        }
                      });
                    },
                  ),
                  ListTile(
                    leading: Radio<String>(
                      value: 'animal',
                      groupValue: tempSortBy,
                      onChanged: (value) {
                        setState(() {
                          tempSortBy = value;
                        });
                      },
                    ),
                    title: const Text('По виду животного'),
                    trailing: tempSortBy == 'animal'
                        ? Icon(tempSortAscending ? Icons.arrow_upward : Icons.arrow_downward)
                        : null,
                    onTap: () {
                      setState(() {
                        if (tempSortBy == 'animal') {
                          tempSortAscending = !tempSortAscending;
                        } else {
                          tempSortBy = 'animal';
                          tempSortAscending = true;
                        }
                      });
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    setState(() {
                      _sortBy = null;
                      _sortAscending = true;
                    });
                  },
                  child: const Text('Сбросить'),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    setState(() {
                      _sortBy = tempSortBy;
                      _sortAscending = tempSortAscending;
                    });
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

  @override
  Widget build(BuildContext context) {
    final trophiesToShow = _getFilteredAndSortedTrophies();
    
    return Scaffold(
      appBar: AppBar(
        title: _showSearch
            ? TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Поиск трофеев...',
                  border: InputBorder.none,
                  hintStyle: TextStyle(color: Colors.white70),
                ),
                style: const TextStyle(color: Colors.white),
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },
              )
            : const Text('Мои трофеи'),
        actions: [
          if (_showSearch)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                setState(() {
                  _showSearch = false;
                  _searchQuery = '';
                });
              },
            )
          else
            IconButton(
              icon: const Icon(Icons.search),
              onPressed: () {
                setState(() => _showSearch = true);
              },
            ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'filter') {
                _showFilterDialog(context);
              } else if (value == 'sort') {
                _showSortDialog(context);
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem<String>(
                value: 'filter',
                child: ListTile(
                  leading: Icon(Icons.filter_list),
                  title: Text('Фильтровать'),
                ),
              ),
              PopupMenuItem<String>(
                value: 'sort',
                child: ListTile(
                  leading: Icon(Icons.sort),
                  title: Text('Сортировать'),
                ),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                children: [
                  // Статистика
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildStatItem(
                            (_stats['total'] ?? 0).toString(),
                            'Всего трофеев',
                            Icons.flag,
                          ),
                          _buildStatItem(
                            (_stats['thisSeason'] ?? 0).toString(),
                            'В этом сезоне',
                            Icons.calendar_month,
                          ),
                          _buildStatItem(
                            ((_stats['animalCounts'] as Map<String, dynamic>?)?['Кабан'] ?? 0).toString(),
                            'Кабанов',
                            Icons.pets,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Информация о фильтрах
                  if (_searchQuery.isNotEmpty || _selectedAnimalFilter != null || _sortBy != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Card(
                        color: const Color.fromARGB(25, 46, 125, 50),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              const Icon(Icons.filter_alt, size: 16, color: Color(0xFF2E7D32)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _getActiveFiltersText(),
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF2E7D32)),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.clear, size: 16),
                                onPressed: () {
                                  setState(() {
                                    _searchQuery = '';
                                    _selectedAnimalFilter = null;
                                    _sortBy = null;
                                    _showSearch = false;
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  // Заголовок списка
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Трофеи',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[800],
                          ),
                        ),
                        Text(
                          '${trophiesToShow.length} из ${_trophies.length}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Карточки трофеев
                  ..._buildTrophyCards(trophiesToShow),
                  
                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  String _getActiveFiltersText() {
    final filters = <String>[];
    
    if (_searchQuery.isNotEmpty) {
      filters.add('Поиск: "$_searchQuery"');
    }
    
    if (_selectedAnimalFilter != null) {
      final selectedAnimal = _animals.firstWhere(
        (animal) => animal['id'].toString() == _selectedAnimalFilter,
        orElse: () => {'name': '...'},
      );
      filters.add('Животное: ${selectedAnimal['name']}');
    }
    
    if (_sortBy != null) {
      String sortText = '';
      switch (_sortBy) {
        case 'date':
          sortText = 'По дате ${_sortAscending ? '(старые)' : '(новые)'}';
          break;
        case 'weight':
          sortText = 'По весу ${_sortAscending ? '(легкие)' : '(тяжелые)'}';
          break;
        case 'animal':
          sortText = 'По животному ${_sortAscending ? 'А-Я' : 'Я-А'}';
          break;
      }
      filters.add('Сортировка: $sortText');
    }
    
    return filters.join(' • ');
  }

  Widget _buildStatItem(String value, String label, IconData icon) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color.fromARGB(25, 46, 125, 50),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: const Color(0xFF2E7D32)),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFF2E7D32),
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }

  List<Widget> _buildTrophyCards(List<Map<String, dynamic>> trophies) {
    if (trophies.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            children: [
              Icon(
                Icons.inbox_outlined,
                size: 64,
                color: Colors.grey[300],
              ),
              const SizedBox(height: 16),
              Text(
                _searchQuery.isNotEmpty || _selectedAnimalFilter != null
                    ? 'Трофеи не найдены'
                    : 'У вас пока нет трофеев',
                style: TextStyle(fontSize: 16, color: Colors.grey[600]),
              ),
              if (_searchQuery.isNotEmpty || _selectedAnimalFilter != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _searchQuery = '';
                        _selectedAnimalFilter = null;
                        _sortBy = null;
                        _showSearch = false;
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color.fromARGB(25, 46, 125, 50),
                      foregroundColor: const Color(0xFF2E7D32),
                      elevation: 0,
                    ),
                    child: const Text('Сбросить фильтры'),
                  ),
                ),
            ],
          ),
        ),
      ];
    }

    return trophies.map((trophy) {
      final animal = trophy['animal_species'] as Map<String, dynamic>?;
      
      // Форматирование даты
      String formattedDate = '';
      if (trophy['date'] != null) {
        try {
          final date = DateTime.parse(trophy['date'] as String);
          formattedDate = '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
        } catch (e) {
          formattedDate = trophy['date'].toString();
        }
      }
      
      return Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: ListTile(
          contentPadding: const EdgeInsets.all(12),
          leading: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: const Color.fromARGB(25, 46, 125, 50),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                animal?['emoji'] ?? '🐾',
                style: const TextStyle(fontSize: 24),
              ),
            ),
          ),
          title: Text(
            animal?['name'] ?? 'Неизвестно',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (trophy['date'] != null && trophy['place_name'] != null)
                Text('$formattedDate • ${trophy['place_name']}'),
              if (trophy['weight'] != null)
                Text('Вес: ${trophy['weight']} кг'),
              if (trophy['gender'] != null || trophy['age'] != null)
                Text(
                  '${_getGenderText(trophy['gender'])} • ${_getAgeText(trophy['age'])}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
            ],
          ),
          trailing: const Icon(Icons.chevron_right, color: Colors.grey),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute( 
                builder: (context) => TrophyDetailScreen(
                  trophyId: trophy['id'].toString(),
                ),
              ),
            ).then((refresh) {
              if (!_isDisposed && mounted) {
                if (refresh == true) {
                  // Если трофей был удален, обновляем данные
                  _loadData();
                }
              }
            });
          },
        ),
      );
    }).toList();
  }

  String _getGenderText(String? gender) {
    switch (gender) {
      case 'male': return 'Самец';
      case 'female': return 'Самка';
      case 'unknown': return 'Неизвестно';
      default: return '';
    }
  }

  String _getAgeText(String? age) {
    switch (age) {
      case 'young': return 'Молодой';
      case 'adult': return 'Взрослый';
      case 'old': return 'Старый';
      case 'unknown': return 'Неизвестно';
      default: return '';
    }
  }
}