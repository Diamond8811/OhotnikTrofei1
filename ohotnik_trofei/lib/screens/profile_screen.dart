import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/trophy_service.dart';
import 'edit_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TrophyService _trophyService = TrophyService();
  Map<String, dynamic>? _profile;
  Map<String, dynamic>? _stats;
  bool _isLoading = true;
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  Future<void> _loadProfile() async {
    // Проверяем, не удален ли уже виджет
    if (_isDisposed) return;
    
    _safeSetState(() => _isLoading = true);
    try {
      final [profile, stats] = await Future.wait([
        _trophyService.getUserProfile(),
        _trophyService.getTrophyStats(),
      ]);
      
      _safeSetState(() {
        _profile = profile;
        _stats = stats;
      });
    } catch (e) {
      print('Ошибка загрузки профиля: $e');
      // Если произошла ошибка, создаем пустой профиль
      final user = Supabase.instance.client.auth.currentUser;
      _safeSetState(() {
        _profile = {
          'username': user?.email?.split('@')[0] ?? 'Охотник',
          'region': 'Не указан',
        };
        _stats = {};
      });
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

  String _getInitials(String? name) {
    if (name == null || name.isEmpty) return '??';
    final parts = name.split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.length >= 2 ? name.substring(0, 2).toUpperCase() : name.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Профиль'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadProfile,
              child: ListView(
                children: [
                  // Аватар и информация
                  Container(
                    color: const Color(0xFF2E7D32),
                    child: Column(
                      children: [
                        const SizedBox(height: 20),
                        CircleAvatar(
                          radius: 50,
                          backgroundColor: Colors.white,
                          child: Text(
                            _getInitials(_profile?['username']),
                            style: const TextStyle(
                              fontSize: 24,
                              color: Color(0xFF2E7D32),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _profile?['username'] ?? user?.email?.split('@')[0] ?? 'Пользователь',
                          style: const TextStyle(
                            fontSize: 22,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _profile?['region'] ?? 'Не указан регион',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                  
                  // Статистика
                  Card(
                    margin: const EdgeInsets.all(16),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Статистика охоты',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _buildStatRow('Всего трофеев:', '${_stats?['total'] ?? 0}'),
                          _buildStatRow('В этом сезоне:', '${_stats?['thisSeason'] ?? 0}'),
                          if (_stats?['mostCommonAnimal'] != null)
                            _buildStatRow('Самый частый трофей:', _stats!['mostCommonAnimal']),
                          _buildStatRow('Дата регистрации:', _formatDate(user?.createdAt)),
                        ],
                      ),
                    ),
                  ),
                  
                  // Настройки
                  Card(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        _buildMenuItem(
                          Icons.person, 
                          'Редактировать профиль', 
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const EditProfileScreen(),
                              ),
                            ).then((_) {
                              if (!_isDisposed && mounted) {
                                _loadProfile();
                              }
                            });
                          }
                        ),
                        _buildMenuItem(
                          Icons.logout, 
                          'Выйти', 
                          isRed: true,
                          onTap: () async {
                            await Supabase.instance.client.auth.signOut();
                          },
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 20),
                  
                  // Информация о версии
                  Center(
                    child: Text(
                      'Версия 1.0.0',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
  
  Widget _buildStatRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
  
  Widget _buildMenuItem(IconData icon, String title, {bool isRed = false, VoidCallback? onTap}) {
    return ListTile(
      leading: Icon(icon, color: isRed ? Colors.red : null),
      title: Text(
        title,
        style: TextStyle(color: isRed ? Colors.red : null),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Неизвестно';
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}.${date.month}.${date.year}';
    } catch (e) {
      return dateString;
    }
  }
}