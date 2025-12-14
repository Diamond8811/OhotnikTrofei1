import 'package:supabase_flutter/supabase_flutter.dart';

class TrophyService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<List<Map<String, dynamic>>> getUserTrophies() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return [];

      final response = await _supabase
          .from('trophies')
          .select('*, animal_species(*)')
          .eq('user_id', userId)
          .order('date', ascending: false);

      return (response as List).cast<Map<String, dynamic>>();
    } catch (e) {
      print('Ошибка загрузки трофеев: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> getTrophyStats() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return {};

      final trophies = await getUserTrophies();
      final total = trophies.length;
      
      final animalCounts = <String, int>{};
      for (final trophy in trophies) {
        final animal = trophy['animal_species'] as Map<String, dynamic>?;
        if (animal != null) {
          final animalName = animal['name'];
          animalCounts[animalName] = (animalCounts[animalName] ?? 0) + 1;
        }
      }
      
      String? mostCommonAnimal;
      int maxCount = 0;
      animalCounts.forEach((animal, count) {
        if (count > maxCount) {
          maxCount = count;
          mostCommonAnimal = animal;
        }
      });

      final now = DateTime.now();
      final currentYear = now.year;
      final currentSeasonStart = DateTime(currentYear, 9, 1);
      final trophiesThisSeason = trophies.where((trophy) {
        final dateStr = trophy['date'];
        if (dateStr == null) return false;
        try {
          final date = DateTime.parse(dateStr);
          return date.isAfter(currentSeasonStart);
        } catch (e) {
          return false;
        }
      }).length;

      return {
        'total': total,
        'mostCommonAnimal': mostCommonAnimal,
        'animalCounts': animalCounts,
        'thisSeason': trophiesThisSeason,
      };
    } catch (e) {
      print('Ошибка загрузки статистики: $e');
      return {};
    }
  }

  Future<List<Map<String, dynamic>>> getAnimalSpecies() async {
    try {
      final response = await _supabase
          .from('animal_species')
          .select()
          .order('category', ascending: true)
          .order('name', ascending: true);

      return (response as List).cast<Map<String, dynamic>>();
    } catch (e) {
      print('Ошибка загрузки видов животных: $e');
      return [];
    }
  }

// В методе getUserProfile() добавьте обработку отсутствия профиля:
Future<Map<String, dynamic>?> getUserProfile() async {
  try {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return null;

    final response = await _supabase
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();

    // Если профиль не найден, создаем его
    if (response == null) {
      final userEmail = _supabase.auth.currentUser?.email;
      await _supabase
          .from('profiles')
          .insert({
            'id': userId,
            'username': userEmail?.split('@')[0] ?? 'Охотник',
            'created_at': DateTime.now().toIso8601String(),
          });
      
      // Получаем созданный профиль
      final newResponse = await _supabase
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
      
      return newResponse as Map<String, dynamic>?;
    }

    return response as Map<String, dynamic>?;
  } catch (e) {
    print('Ошибка получения профиля: $e');
    return null;
  }
}

  Future<void> updateUserProfile(Map<String, dynamic> profile) async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return;

      await _supabase
          .from('profiles')
          .upsert({
            'id': userId, 
            ...profile, 
            'updated_at': DateTime.now().toIso8601String()
          });
    } catch (e) {
      print('Ошибка обновления профиля: $e');
      rethrow;
    }
  }

  Future<void> addTrophy(Map<String, dynamic> trophy) async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return;

      await _supabase
          .from('trophies')
          .insert({...trophy, 'user_id': userId});
    } catch (e) {
      print('Ошибка добавления трофея: $e');
      rethrow;
    }
  }

  

  Future<void> deleteTrophy(String trophyId) async {
    try {
      await _supabase
          .from('trophies')
          .delete()
          .eq('id', trophyId);
    } catch (e) {
      print('Ошибка удаления трофея: $e');
      rethrow;
    }
  }
}