import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/trophy_service.dart';

class AnimalGuideScreen extends StatefulWidget {
  const AnimalGuideScreen({super.key});

  @override
  State<AnimalGuideScreen> createState() => _AnimalGuideScreenState();
}

class _AnimalGuideScreenState extends State<AnimalGuideScreen> {
  final TrophyService _trophyService = TrophyService();
  List<Map<String, dynamic>> _animals = [];
  List<Map<String, dynamic>> _filteredAnimals = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String? _selectedCategory;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadAnimals();
  }

  Future<void> _loadAnimals() async {
    setState(() => _isLoading = true);
    try {
      final animals = await _trophyService.getAnimalSpecies();
      setState(() {
        _animals = animals;
        _filteredAnimals = animals;
      });
    } catch (e) {
      print('Ошибка загрузки животных: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _filterAnimals() {
    List<Map<String, dynamic>> result = _animals;

    if (_searchQuery.isNotEmpty) {
      result = result.where((animal) {
        final name = animal['name']?.toString().toLowerCase() ?? '';
        final description = animal['description']?.toString().toLowerCase() ?? '';
        final query = _searchQuery.toLowerCase();
        return name.contains(query) || description.contains(query);
      }).toList();
    }

    if (_selectedCategory != null) {
      result = result.where((animal) {
        return animal['category'] == _selectedCategory;
      }).toList();
    }

    setState(() => _filteredAnimals = result);
    
    // Прокрутка в начало
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  List<String> _getCategories() {
    final categories = <String>{};
    for (final animal in _animals) {
      if (animal['category'] != null) {
        categories.add(animal['category'].toString());
      }
    }
    return categories.toList()..sort();
  }

  @override
  Widget build(BuildContext context) {
    final categories = _getCategories();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Справочник животных'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAnimals,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Поиск и фильтры
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Поиск животных...',
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () {
                                    setState(() => _searchQuery = '');
                                    _filterAnimals();
                                  },
                                )
                              : null,
                        ),
                        onChanged: (value) {
                          setState(() => _searchQuery = value);
                          _filterAnimals();
                        },
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 40,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            FilterChip(
                              label: const Text('Все'),
                              selected: _selectedCategory == null,
                              onSelected: (selected) {
                                setState(() => _selectedCategory = null);
                                _filterAnimals();
                              },
                            ),
                            ...categories.map((category) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: FilterChip(
                                  label: Text(category),
                                  selected: _selectedCategory == category,
                                  onSelected: (selected) {
                                    setState(() => _selectedCategory = selected ? category : null);
                                    _filterAnimals();
                                  },
                                ),
                              );
                            }).toList(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Статистика
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Найдено: ${_filteredAnimals.length} животных',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'Всего: ${_animals.length} видов',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                
                // Список животных
                Expanded(
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(12),
                    itemCount: _filteredAnimals.length,
                    itemBuilder: (context, index) {
                      final animal = _filteredAnimals[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: const Color(0xFF2E7D32).withOpacity(0.1),
                            child: Text(
                              animal['emoji']?.toString() ?? '🐾',
                              style: const TextStyle(fontSize: 20),
                            ),
                          ),
                          title: Text(
                            animal['name']?.toString() ?? 'Неизвестно',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (animal['category'] != null)
                                Text(
                                  'Категория: ${animal['category']}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              if (animal['hunting_season'] != null)
                                Text(
                                  'Сезон охоты: ${animal['hunting_season']}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: const Color(0xFF2E7D32),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              if (animal['description'] != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    animal['description'].toString(),
                                    style: const TextStyle(fontSize: 12),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                          ),
                          trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                          onTap: () {
                            _showAnimalDetails(context, animal);
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  void _showAnimalDetails(BuildContext context, Map<String, dynamic> animal) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.9,
          minChildSize: 0.5,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  // Заголовок
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2E7D32).withOpacity(0.1),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    child: Row(
                      children: [
                        Text(
                          animal['emoji']?.toString() ?? '🐾',
                          style: const TextStyle(fontSize: 40),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                animal['name']?.toString() ?? 'Неизвестно',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (animal['category'] != null)
                                Text(
                                  animal['category'].toString(),
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey[600],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Детали
                  Expanded(
                    child: SingleChildScrollView(
                      controller: scrollController,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (animal['description'] != null) ...[
                            const Text(
                              'Описание',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              animal['description'].toString(),
                              style: const TextStyle(fontSize: 16, height: 1.5),
                            ),
                            const SizedBox(height: 20),
                          ],
                          
                          if (animal['hunting_season'] != null) ...[
                            const Text(
                              'Сезон охоты',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2E7D32).withOpacity(0.05),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                animal['hunting_season'].toString(),
                                style: const TextStyle(
                                  fontSize: 16,
                                  color: Color(0xFF2E7D32),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],
                          
                          // Интересные факты
                          const Text(
                            'Интересные факты',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ..._getAnimalFacts(animal).map((fact) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.circle, size: 8, color: Color(0xFF2E7D32)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      fact,
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ],
                      ),
                    ),
                  ),
                  
                  // Кнопка закрытия
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2E7D32),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        child: const Text('Закрыть'),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  List<String> _getAnimalFacts(Map<String, dynamic> animal) {
    final name = animal['name']?.toString().toLowerCase() ?? '';
    final category = animal['category']?.toString().toLowerCase() ?? '';
    
    final facts = <String>[];
    
    // Примерные факты
    if (category.contains('копытные')) {
      facts.add('Являются объектом промысловой и спортивной охоты');
      facts.add('Имеют большое значение в экосистеме');
    }
    
    if (category.contains('хищные')) {
      facts.add('Регулируют численность других видов животных');
      facts.add('Имеют сложную социальную организацию');
    }
    
    if (category.contains('птицы')) {
      facts.add('Перелётные виды совершают длительные миграции');
      facts.add('Имеют важное значение для биологического разнообразия');
    }
    
    if (name.contains('кабан')) {
      facts.add('Самый крупный представитель семейства свиней');
      facts.add('Может развивать скорость до 40 км/ч');
    }
    
    if (name.contains('лось')) {
      facts.add('Самый крупный представитель семейства оленевых');
      facts.add('Рога имеют только самцы');
    }
    
    if (name.contains('волк')) {
      facts.add('Живут в стаях с четкой иерархией');
      facts.add('Могут пробегать до 50 км в день');
    }
    
    if (name.contains('утка')) {
      facts.add('Отличные пловцы и ныряльщики');
      facts.add('Сезон охоты обычно осенью');
    }
    
    if (facts.isEmpty) {
      facts.add('Информация скоро будет дополнена');
    }
    
    return facts;
  }
}