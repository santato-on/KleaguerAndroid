import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:convert';

// Background message handler
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print('========== 백그라운드 메시지 수신 ==========');
  print('메시지 ID: ${message.messageId}');
  print('제목: ${message.notification?.title}');
  print('내용: ${message.notification?.body}');
  print('데이터: ${message.data}');
  
  // 알림 저장
  try {
    await _saveNotification(message);
    print('백그라운드 알림 저장 완료');
  } catch (e) {
    print('백그라운드 알림 저장 실패: $e');
  }
}

// 알림 저장 함수
Future<void> _saveNotification(RemoteMessage message) async {
  try {
    print('알림 저장 시작...');
    
    final prefs = await SharedPreferences.getInstance();
    final notificationsJson = prefs.getString('notifications') ?? '[]';
    print('기존 알림 데이터: $notificationsJson');
    
    final List<dynamic> notifications = jsonDecode(notificationsJson);
    print('파싱된 알림 개수: ${notifications.length}');
    
    final newNotification = {
      'title': message.notification?.title ?? '알림',
      'body': message.notification?.body ?? '',
      'data': message.data,
      'timestamp': DateTime.now().toIso8601String(),
    };
    
    print('새 알림 추가: $newNotification');
    
    notifications.insert(0, newNotification);
    print('삽입 후 알림 개수: ${notifications.length}');
    
    // 일주일 이상 지난 알림 제거
    final now = DateTime.now();
    notifications.removeWhere((notification) {
      try {
        final timestamp = DateTime.parse(notification['timestamp']);
        final difference = now.difference(timestamp);
        return difference.inDays >= 7;
      } catch (e) {
        return false;
      }
    });
    
    print('7일 이상 지난 알림 제거 후 개수: ${notifications.length}');
    
    // 최대 100개까지만 저장
    if (notifications.length > 100) {
      notifications.removeRange(100, notifications.length);
    }
    
    final encodedJson = jsonEncode(notifications);
    await prefs.setString('notifications', encodedJson);
    print('SharedPreferences에 저장 완료');
    print('저장된 JSON 길이: ${encodedJson.length}');
    
  } catch (e) {
    print('❌ 알림 저장 실패: $e');
    print('에러 스택트레이스:');
    print(e);
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Firebase 초기화
  await Firebase.initializeApp();
  
  // Background message handler 등록
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  
  // 포그라운드 메시지 핸들러 전역 등록
  FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
    print('========== 포그라운드 메시지 수신 ==========');
    print('메시지 ID: ${message.messageId}');
    print('제목: ${message.notification?.title}');
    print('내용: ${message.notification?.body}');
    print('데이터: ${message.data}');
    
    // 알림 저장
    await _saveNotification(message);
    print('알림 저장 완료');
  });
  
  // 앱이 백그라운드에서 알림을 통해 열려질 때 핸들러
  FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) async {
    print('========== 알림을 통해 앱 열림 ==========');
    print('메시지 ID: ${message.messageId}');
    print('제목: ${message.notification?.title}');
    print('내용: ${message.notification?.body}');
    print('데이터: ${message.data}');
    
    // 알림 저장
    await _saveNotification(message);
    print('알림 저장 완료');
  });
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kleaguer',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const InitialSetupPage(),
    );
  }
}

// 초기 설정 페이지
class InitialSetupPage extends StatefulWidget {
  const InitialSetupPage({super.key});

  @override
  State<InitialSetupPage> createState() => _InitialSetupPageState();
}

class _InitialSetupPageState extends State<InitialSetupPage> {
  bool _isLoading = true;
  String _statusMessage = 'FCM 토큰 생성 중...';
  String? _userId;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    try {
      // 저장된 user_id 확인
      final prefs = await SharedPreferences.getInstance();
      String? savedUserId = prefs.getString('user_id');
      
      if (savedUserId != null) {
        _userId = savedUserId;
        setState(() => _statusMessage = '저장된 계정으로 로그인 중...');
        
        // 저장된 구독 정보 확인
        final subscribedPlayersJson = prefs.getString('subscribed_players');
        if (subscribedPlayersJson != null && subscribedPlayersJson.isNotEmpty) {
          try {
            final List<dynamic> playersList = jsonDecode(subscribedPlayersJson);
            // 빈 배열이어도 한 번 구독을 설정했다는 의미이므로 SubscribedPlayersPage로 이동
            final players = playersList.map((player) => {
              'id': player['id'] ?? 0,
              'name': player['name']?.toString() ?? '',
              'team': player['team']?.toString() ?? '',
              'club': player['club']?.toString() ?? '',
              'league': player['league']?.toString() ?? '',
              'next_match_time': player['next_match_time']?.toString() ?? '',
              'next_match_link': player['next_match_link']?.toString() ?? '',
            }).toList();
            
            if (mounted) {
              print('[InitialSetupPage] 저장된 구독 정보 로드: ${playersList.length}명');
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (context) => SubscribedPlayersPage(userId: _userId, players: players),
                ),
              );
              return;
            }
          } catch (e) {
            print('저장된 구독 정보 로드 실패: $e');
          }
        }
        
        // 서버에서 구독 리스트 확인
        try {
          setState(() => _statusMessage = '구독 정보 확인 중...');
          final response = await http.post(
            Uri.parse('http://100.116.197.50:8000/kleaguers/api/subscriptions/list/'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'user_id': _userId}),
          );
          
          if (response.statusCode == 200) {
            final Map<String, dynamic> responseData = jsonDecode(utf8.decode(response.bodyBytes));
            final List<dynamic> playersList = responseData['subscriptions'] ?? [];
            
            print('서버 응답 데이터: $responseData');
            print('선수 리스트 첫 번째 항목: ${playersList.isNotEmpty ? playersList[0] : "없음"}');
            
            if (playersList.isNotEmpty && mounted) {
              // 구독한 선수가 있으면 구독 완료 페이지로 이동
              final players = playersList.map((player) => {
                'id': player['id'] ?? 0,
                'name': player['name_k']?.toString() ?? player['name']?.toString() ?? '',
                'team': player['team']?.toString() ?? '',
                'club': player['club']?.toString() ?? '',
                'league': player['league']?.toString() ?? '',
                'next_match_time': player['next_match_time']?.toString() ?? '',
              }).toList();
              
              // 로컬에도 저장
              await prefs.setString('subscribed_players', jsonEncode(players));
              
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (context) => SubscribedPlayersPage(userId: _userId, players: players),
                ),
              );
              return;
            }
          }
        } catch (e) {
          print('구독 리스트 확인 실패: $e');
        }
      } else {
        // 새로운 user_id 등록
        setState(() => _statusMessage = '알림 권한 요청 중...');
        await Permission.notification.request();
        
        setState(() => _statusMessage = 'FCM 토큰 가져오는 중...');
        String? token = await FirebaseMessaging.instance.getToken();
        
        if (token != null) {
          setState(() => _statusMessage = '서버에 토큰 등록 중...');
          final response = await http.post(
            Uri.parse('http://100.116.197.50:8000/kleaguers/fcm/register/'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'token': token, 'device_type': 'android'}),
          );
          
          if (response.statusCode == 200) {
            final Map<String, dynamic> responseData = jsonDecode(utf8.decode(response.bodyBytes));
            _userId = responseData['user_id']?.toString();
            
            // user_id 저장
            if (_userId != null) {
              await prefs.setString('user_id', _userId!);
            }
          }
        }
      }
      
      await Future.delayed(const Duration(milliseconds: 500));
      
      if (mounted) {
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) => SportSelectionPage(
              userId: _userId,
              canPop: false,  // 초기 설정이므로 뒤로가기 없음
            ),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              return SlideTransition(
                position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero).animate(animation),
                child: child,
              );
            },
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _statusMessage = '오류: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.blue.shade700, Colors.blue.shade900],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.sports_soccer, size: 100, color: Colors.white),
              const SizedBox(height: 30),
              const Text('Kleaguer', style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 60),
              if (_isLoading) const CircularProgressIndicator(color: Colors.white),
              const SizedBox(height: 20),
              Text(_statusMessage, style: const TextStyle(color: Colors.white70)),
            ],
          ),
        ),
      ),
    );
  }
}

// 종목 선택 페이지
class SportSelectionPage extends StatefulWidget {
  final String? userId;
  final bool canPop;  // 뒤로가기 버튼 표시 여부
  
  const SportSelectionPage({super.key, this.userId, this.canPop = false});

  @override
  State<SportSelectionPage> createState() => _SportSelectionPageState();
}

class _SportSelectionPageState extends State<SportSelectionPage> {
  final Set<int> _selectedSportIds = {};
  List<Map<String, dynamic>> _sports = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadSports();
  }

  Future<void> _loadSports() async {
    try {
      final response = await http.get(
        Uri.parse('http://100.116.197.50:8000/kleaguers/api/sports/'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = jsonDecode(utf8.decode(response.bodyBytes));
        final List<dynamic> sportsList = responseData['sports'] ?? [];
        
        setState(() {
          _sports = sportsList.asMap().entries.map((entry) {
            int index = entry.key + 1;
            String nameK = entry.value is Map ? (entry.value['name_k']?.toString() ?? '') : entry.value?.toString() ?? '';
            String englishName = entry.value is Map ? (entry.value['name']?.toString() ?? '') : '';
            return {
              'id': index,
              'name': nameK,
              'englishName': englishName,
              'icon': englishName == 'Soccer' ? Icons.sports_soccer : Icons.sports_baseball,
            };
          }).toList();
          _isLoading = false;
        });
      } else {
        throw Exception('서버 응답 오류: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = '서버 연결에 실패했습니다.\n연결 상태를 확인해주세요.';
      });
      _showErrorDialog();
    }
  }

  void _showErrorDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('연결 실패'),
        content: Text(_errorMessage ?? '알 수 없는 오류가 발생했습니다.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (context) => const MyApp()),
                (route) => false,
              );
            },
            child: const Text('확인'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return PopScope(
        canPop: widget.canPop,
        onPopInvokedWithResult: (didPop, result) {
          if (!widget.canPop) {
            // 뒤로가기 버튼 차단 시 구독 선수 목록으로 이동
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (context) => const MyApp()),
              (route) => false,
            );
          }
        },
        child: Scaffold(
          appBar: AppBar(
            title: const Text('관심 종목 선택'),
            backgroundColor: Colors.blue.shade700,
            foregroundColor: Colors.white,
            leading: widget.canPop
                ? IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (context) => const MyApp()),
                        (route) => false,
                      );
                    },
                  )
                : null,
          ),
          body: const Center(
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }
    return PopScope(
      canPop: widget.canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!widget.canPop) {
          // 뒤로가기 버튼 차단 시 구독 선수 목록으로 이동
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const MyApp()),
            (route) => false,
          );
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('관심 종목 선택'),
          backgroundColor: Colors.blue.shade700,
          foregroundColor: Colors.white,
          leading: widget.canPop
              ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (context) => const MyApp()),
                      (route) => false,
                    );
                  },
                )
              : null,
        ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            color: Colors.blue.shade700,
            child: const Column(
              children: [
                Icon(Icons.sports, size: 60, color: Colors.white),
                SizedBox(height: 10),
                Text('어떤 종목을 좋아하시나요?', style: TextStyle(fontSize: 24, color: Colors.white, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _sports.length,
              itemBuilder: (context, index) {
                final sport = _sports[index];
                final isSelected = _selectedSportIds.contains(sport['id']);
                
                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        if (isSelected) {
                          _selectedSportIds.remove(sport['id']);
                        } else {
                          _selectedSportIds.add(sport['id']);
                        }
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.blue.shade50 : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: isSelected ? Colors.blue : Colors.grey.shade300, width: 2),
                      ),
                      child: Row(
                        children: [
                          Icon(sport['icon'], size: 40, color: isSelected ? Colors.blue : Colors.grey),
                          const SizedBox(width: 20),
                          Text(sport['name'], style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: isSelected ? Colors.blue : Colors.black87)),
                          const Spacer(),
                          Icon(isSelected ? Icons.check_circle : Icons.circle_outlined, color: isSelected ? Colors.blue : Colors.grey),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _selectedSportIds.isEmpty ? null : () async {
                  final selectedNames = _sports
                      .where((sport) => _selectedSportIds.contains(sport['id']))
                      .map((sport) => sport['name'] as String)
                      .toList();
                  
                  // 기존 구독 선수 정보 가져오기
                  final prefs = await SharedPreferences.getInstance();
                  final subscribedPlayersJson = prefs.getString('subscribed_players');
                  print('[SportSelectionPage] 로컬 저장 구독선수 JSON: $subscribedPlayersJson');
                  List<int> existingSubscribedIds = [];
                  if (subscribedPlayersJson != null && subscribedPlayersJson.isNotEmpty) {
                    try {
                      final List<dynamic> playersList = jsonDecode(subscribedPlayersJson);
                      print('[SportSelectionPage] 로컬 저장 선수 목록:');
                      for (var p in playersList) {
                        print('  - ID: ${p['id']}, Player_ID: ${p['player_id']}, Name: ${p['name']}');
                      }
                      existingSubscribedIds = playersList.map((p) {
                        // player_id 필드가 있으면 사용, 없으면 id 사용
                        return (p['player_id'] ?? p['id']) as int;
                      }).toList();
                      print('[SportSelectionPage] 추출된 기존 구독 ID: $existingSubscribedIds');
                    } catch (e) {
                      print('기존 구독 정보 파싱 실패: $e');
                    }
                  }
                  
                  if (mounted) {
                    Navigator.push(
                      context,
                      PageRouteBuilder(
                        pageBuilder: (context, animation, secondaryAnimation) => PlayerSelectionPage(
                          userId: widget.userId,
                          selectedSportIds: _selectedSportIds.toList(),
                          selectedSportNames: selectedNames,
                          existingSubscribedIds: existingSubscribedIds,
                        ),
                        transitionsBuilder: (context, animation, secondaryAnimation, child) {
                          return SlideTransition(
                            position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero).animate(animation),
                            child: child,
                          );
                        },
                      ),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade700, padding: const EdgeInsets.symmetric(vertical: 16)),
                child: Text(_selectedSportIds.isEmpty ? '종목 선택' : '다음 (${_selectedSportIds.length}개)', style: const TextStyle(fontSize: 18, color: Colors.white)),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

// 선수 선택 페이지
class PlayerSelectionPage extends StatefulWidget {
  final String? userId;
  final List<int> selectedSportIds;
  final List<String> selectedSportNames;
  final List<int> existingSubscribedIds;
  
  const PlayerSelectionPage({
    super.key,
    this.userId,
    required this.selectedSportIds,
    required this.selectedSportNames,
    this.existingSubscribedIds = const [],
  });

  @override
  State<PlayerSelectionPage> createState() => _PlayerSelectionPageState();
}

class _PlayerSelectionPageState extends State<PlayerSelectionPage> {
  late Set<int> _selectedPlayerIds;
  List<Map<String, dynamic>> _allPlayers = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    print('[PlayerSelectionPage.initState] 받은 existingSubscribedIds: ${widget.existingSubscribedIds}');
    _selectedPlayerIds = Set.from(widget.existingSubscribedIds);
    _loadPlayers();
  }

  Future<void> _loadPlayers() async {
    try {
      final response = await http.post(
        Uri.parse('http://100.116.197.50:8000/kleaguers/api/players/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'user_id': widget.userId,
          'sports': widget.selectedSportNames
        }),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = jsonDecode(utf8.decode(response.bodyBytes));
        final List<dynamic> playersList = responseData['players'] ?? [];
        
        print('[PlayerSelectionPage] 받은 선수 목록: ${playersList.length}명');
        print('[PlayerSelectionPage] 기존 구독 ID: ${widget.existingSubscribedIds}');
        
        setState(() {
          _allPlayers = playersList.map((player) => {
            'id': player['id'] ?? 0,
            'player_id': player['id'] ?? 0,
            'name': player['name_k']?.toString() ?? '',
            'team': player['team']?.toString() ?? '',
            'club': player['club']?.toString() ?? '',
            'league': player['league']?.toString() ?? '',
          }).toList();
          _isLoading = false;
        });
        
        print('[PlayerSelectionPage] 선택된 ID: $_selectedPlayerIds');
      } else {
        throw Exception('서버 응답 오류: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = '서버 연결에 실패했습니다.\n연결 상태를 확인해주세요.';
      });
      _showErrorDialog();
    }
  }

  void _showErrorDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('연결 실패'),
        content: Text(_errorMessage ?? '알 수 없는 오류가 발생했습니다.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (context) => const MyApp()),
                (route) => false,
              );
            },
            child: const Text('확인'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('선수 구독'),
          backgroundColor: Colors.blue.shade700,
          foregroundColor: Colors.white,
        ),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('선수 구독'),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: Colors.blue.shade700,
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Icons.people, size: 24, color: Colors.white),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('구독할 선수 선택', style: TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold)),
                          Text('${_selectedPlayerIds.length}명 선택', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          setState(() {
                            _selectedPlayerIds = Set.from(_allPlayers.map((p) => p['id']));
                          });
                        },
                        icon: const Icon(Icons.check_box, size: 16),
                        label: const Text('전체 선택', style: TextStyle(fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.blue.shade700,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          setState(() {
                            _selectedPlayerIds.clear();
                          });
                        },
                        icon: const Icon(Icons.check_box_outline_blank, size: 16),
                        label: const Text('전체 해제', style: TextStyle(fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.blue.shade700,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _allPlayers.length,
              itemBuilder: (context, index) {
                final player = _allPlayers[index];
                final isSelected = _selectedPlayerIds.contains(player['id']);
                
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        if (isSelected) {
                          _selectedPlayerIds.remove(player['id']);
                        } else {
                          _selectedPlayerIds.add(player['id']);
                        }
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.blue.shade50 : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: isSelected ? Colors.blue : Colors.grey.shade300, width: 2),
                      ),
                      child: Row(
                        children: [
                          Container(width: 60, height: 60, decoration: BoxDecoration(color: Colors.blue.shade100, borderRadius: BorderRadius.circular(10)), child: const Center(child: Text('⚽', style: TextStyle(fontSize: 30)))),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(player['name'], style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isSelected ? Colors.blue : Colors.black87)),
                                const SizedBox(height: 4),
                                if (player['club'] != null && player['club'].toString().isNotEmpty)
                                  Text(
                                    player['club'],
                                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700, fontWeight: FontWeight.w500),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                if (player['league'] != null && player['league'].toString().isNotEmpty)
                                  Text(
                                    player['league'],
                                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                          ),
                          Icon(isSelected ? Icons.check_circle : Icons.circle_outlined, color: isSelected ? Colors.blue : Colors.grey),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final data = {
                    'user_id': widget.userId,
                    'player_ids': _selectedPlayerIds.toList(),
                  };
                  
                  try {
                    final response = await http.post(
                      Uri.parse('http://100.116.197.50:8000/kleaguers/api/subscriptions/'),
                      headers: {'Content-Type': 'application/json'},
                      body: jsonEncode(data),
                    );
                    
                    if (response.statusCode == 200) {
                      final Map<String, dynamic> responseData = jsonDecode(utf8.decode(response.bodyBytes));
                      
                      if (responseData['success'] == true && context.mounted) {
                        // 구독한 선수 정보 추출
                        final subscribedPlayers = _allPlayers
                            .where((player) => _selectedPlayerIds.contains(player['id']))
                            .toList();
                        
                        // 구독 정보를 로컬에 저장 (빈 배열 포함)
                        final prefs = await SharedPreferences.getInstance();
                        final playersJson = jsonEncode(subscribedPlayers);
                        await prefs.setString('subscribed_players', playersJson);
                        print('[PlayerSelectionPage] 로컬에 저장된 구독 선수: $subscribedPlayers');
                        
                        // 구독 완료 페이지로 이동
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (context) => SubscribedPlayersPage(
                              userId: widget.userId,
                              players: subscribedPlayers,
                            ),
                          ),
                          (route) => false,
                        );
                      }
                    } else {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('구독 요청 실패')),
                        );
                      }
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('전송 실패: $e')),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade700, padding: const EdgeInsets.symmetric(vertical: 16)),
                child: Text(_selectedPlayerIds.isEmpty ? '선택 없이 진행' : '완료 (${_selectedPlayerIds.length}명)', style: const TextStyle(fontSize: 18, color: Colors.white)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// 구독한 선수 목록 페이지
class SubscribedPlayersPage extends StatefulWidget {
  final String? userId;
  final List<Map<String, dynamic>> players;
  
  const SubscribedPlayersPage({super.key, this.userId, required this.players});

  @override
  State<SubscribedPlayersPage> createState() => _SubscribedPlayersPageState();
}

class _SubscribedPlayersPageState extends State<SubscribedPlayersPage> with WidgetsBindingObserver {
  late List<Map<String, dynamic>> _currentPlayers;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _currentPlayers = List.from(widget.players);
    WidgetsBinding.instance.addObserver(this);
    // 초기 로드 시 백그라운드에서 서버 데이터 가져오기
    _refreshPlayersFromServer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // 앱이 포그라운드로 돌아올 때 새로고침
    if (state == AppLifecycleState.resumed) {
      _refreshPlayersFromServer();
    }
  }

  Future<void> _refreshPlayersFromServer() async {
    if (_isRefreshing || widget.userId == null) return;
    
    setState(() {
      _isRefreshing = true;
    });

    try {
      print('서버에서 구독 리스트 새로고침 중...');
      final response = await http.post(
        Uri.parse('http://100.116.197.50:8000/kleaguers/api/subscriptions/list/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'user_id': widget.userId}),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = jsonDecode(utf8.decode(response.bodyBytes));
        final List<dynamic> playersList = responseData['subscriptions'] ?? [];

        print('구독 리스트 서버 응답: $responseData');
        print('선수 수: ${playersList.length}');
        if (playersList.isNotEmpty) {
          print('첫 번째 선수 데이터: ${playersList[0]}');
        }

        if (playersList.isNotEmpty) {
          final updatedPlayers = playersList.map((player) {
            final matchLink = player['next_match_link']?.toString() ?? '';
            print('[DEBUG] player_id: ${player['player_id']}, next_match_link: $matchLink');
            return {
              'id': player['player_id'] ?? 0,  // 중요: subscription의 player_id를 id로 저장
              'name': player['name_k']?.toString() ?? player['name']?.toString() ?? '',
              'team': player['team']?.toString() ?? '',
              'club': player['club']?.toString() ?? '',
              'league': player['league']?.toString() ?? '',
              'next_match_time': player['next_match_time']?.toString() ?? '',
              'next_match_link': matchLink,
            };
          }).toList();

          print('파싱된 선수 데이터 첫 번째: ${updatedPlayers[0]}');

          // 로컬에도 저장
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('subscribed_players', jsonEncode(updatedPlayers));

          setState(() {
            _currentPlayers = updatedPlayers;
          });
          
          print('구독 리스트 업데이트 완료: ${updatedPlayers.length}명');
        }
      }
    } catch (e) {
      print('구독 리스트 새로고침 실패: $e');
    } finally {
      setState(() {
        _isRefreshing = false;
      });
    }
  }

  String _formatNextMatch(String? nextMatchTime) {
    if (nextMatchTime == null || nextMatchTime.isEmpty) {
      return '경기 일정 미정';
    }

    try {
      // UTC 시간을 파싱
      final matchTimeUTC = DateTime.parse(nextMatchTime);
      // 로컬 시간으로 변환
      final matchTime = matchTimeUTC.toLocal();
      // 항상 날짜로 표기: MM/DD(요일) HH:MM
      final weekdays = ['월', '화', '수', '목', '금', '토', '일'];
      final weekday = weekdays[matchTime.weekday - 1];
      final hour = matchTime.hour.toString().padLeft(2, '0');
      final minute = matchTime.minute.toString().padLeft(2, '0');
      return '${matchTime.month}/${matchTime.day}($weekday) $hour:$minute';
    } catch (e) {
      return nextMatchTime;
    }
  }

  Future<void> _removePlayer(int playerId) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('구독 취소'),
        content: const Text('이 선수의 구독을 취소하시겠습니까?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('아니오'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(context).pop();
              
              try {
                final remainingPlayerIds = _currentPlayers
                    .where((p) => p['id'] != playerId)
                    .map((p) => p['id'] as int)
                    .toList();
                
                final requestBody = {
                  'user_id': widget.userId,
                  'player_ids': remainingPlayerIds,
                };
                
                print('구독 취소 요청: $requestBody');
                
                final response = await http.post(
                  Uri.parse('http://100.116.197.50:8000/kleaguers/api/subscriptions/'),
                  headers: {'Content-Type': 'application/json'},
                  body: jsonEncode(requestBody),
                );
                
                print('서버 응답 상태코드: ${response.statusCode}');
                print('서버 응답 본문: ${response.body}');
                
                if (response.statusCode == 200 || response.statusCode == 201) {
                  // 서버 응답 성공 - 로컬 저장소 업데이트
                  if (mounted) {
                    final prefs = await SharedPreferences.getInstance();
                    final updatedPlayers = _currentPlayers.where((p) => p['id'] != playerId).toList();
                    await prefs.setString('subscribed_players', jsonEncode(updatedPlayers));
                    
                    print('업데이트된 로컬 리스트: $updatedPlayers');
                    
                    // 상태 업데이트
                    setState(() {
                      _currentPlayers = updatedPlayers;
                    });
                    
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('구독이 취소되었습니다')),
                    );
                  }
                } else {
                  // 서버 응답 실패 - 로컬 상태 유지, 에러 메시지만 표시
                  if (mounted) {
                    print('서버 오류 발생');
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('서버 오류: ${response.statusCode}'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              } catch (e) {
                if (mounted) {
                  print('예외 발생: $e');
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('오류: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            child: const Text('예', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Text('내 구독'),
            if (_isRefreshing) ...[
              const SizedBox(width: 12),
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
            ],
          ],
        ),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const NotificationHistoryPage()),
              );
            },
            tooltip: '알림 내역',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isRefreshing ? null : _refreshPlayersFromServer,
            tooltip: '새로고침',
          ),
        ],
      ),
      body: _currentPlayers.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.sports_soccer, size: 80, color: Colors.grey.shade300),
                  const SizedBox(height: 20),
                  Text(
                    '구독 중인 선수가 없습니다',
                    style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 30),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(
                          builder: (context) => SportSelectionPage(
                            userId: widget.userId,
                            canPop: true,  // 구독 선수 없어도 뒤로가기 가능
                          ),
                        ),
                        (route) => false,
                      );
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade700),
                    child: const Text('새로운 선수 구독', style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  color: Colors.blue.shade700,
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle, size: 32, color: Colors.white),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${_currentPlayers.length}명 구독 중', style: const TextStyle(fontSize: 18, color: Colors.white, fontWeight: FontWeight.bold)),
                            const Text('선수들의 선발 출전 시 알림을 보내드립니다', style: TextStyle(color: Colors.white70, fontSize: 11)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _currentPlayers.length,
                    itemBuilder: (context, index) {
                      final player = _currentPlayers[index];
                      
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.blue.shade200, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.grey.shade200,
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                color: Colors.blue.shade100,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Center(
                                child: Text('⚽', style: TextStyle(fontSize: 30)),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    player['name'],
                                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
                                  ),
                                  const SizedBox(height: 4),
                                  if (player['club'] != null && player['club'].toString().isNotEmpty)
                                    Row(
                                      children: [
                                        Icon(Icons.shield, size: 14, color: Colors.grey.shade600),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            player['club'],
                                            style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (player['league'] != null && player['league'].toString().isNotEmpty)
                                    Row(
                                      children: [
                                        Icon(Icons.emoji_events, size: 14, color: Colors.grey.shade600),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            player['league'],
                                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (player['next_match_time'] != null && player['next_match_time'].toString().isNotEmpty)
                                    Row(
                                      children: [
                                        Icon(Icons.schedule, size: 14, color: Colors.blue.shade700),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            _formatNextMatch(player['next_match_time']),
                                            style: TextStyle(fontSize: 12, color: Colors.blue.shade700, fontWeight: FontWeight.w500),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  // 기존 team 필드가 club과 다를 경우 표시
                                  if (player['team'] != null && player['team'].toString().isNotEmpty && player['team'] != player['club'])
                                    Text(
                                      player['team'],
                                      style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                                    ),
                                ],
                              ),
                            ),
                            PopupMenuButton(
                              onSelected: (value) async {
                                if (value == 'remove') {
                                  _removePlayer(player['id'] as int);
                                } else if (value == 'match_info') {
                                  final matchLink = player['next_match_link']?.toString() ?? '';
                                  if (matchLink.isNotEmpty) {
                                    final uri = Uri.parse(matchLink);
                                    if (await canLaunchUrl(uri)) {
                                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                                    } else {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('링크를 열 수 없습니다')),
                                        );
                                      }
                                    }
                                  } else {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('경기 정보가 없습니다')),
                                      );
                                    }
                                  }
                                }
                              },
                              itemBuilder: (context) => [
                                const PopupMenuItem(
                                  value: 'match_info',
                                  child: Row(
                                    children: [
                                      Icon(Icons.sports_soccer, color: Colors.blue),
                                      SizedBox(width: 8),
                                      Text('경기 정보'),
                                    ],
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'remove',
                                  child: Row(
                                    children: [
                                      Icon(Icons.delete, color: Colors.red),
                                      SizedBox(width: 8),
                                      Text('구독 취소', style: TextStyle(color: Colors.red)),
                                    ],
                                  ),
                                ),
                              ],
                              icon: Icon(Icons.more_vert, color: Colors.blue.shade700),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (context) => SportSelectionPage(
                              userId: widget.userId,
                              canPop: true,  // 구독 중일 때는 뒤로가기 있음
                            ),
                          ),
                          (route) => false,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade700,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text('새로운 선수 추가', style: TextStyle(fontSize: 18, color: Colors.white)),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

// 알림 내역 페이지
class NotificationHistoryPage extends StatefulWidget {
  const NotificationHistoryPage({super.key});

  @override
  State<NotificationHistoryPage> createState() => _NotificationHistoryPageState();
}

class _NotificationHistoryPageState extends State<NotificationHistoryPage> {
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final notificationsJson = prefs.getString('notifications') ?? '[]';
      final List<dynamic> notifications = jsonDecode(notificationsJson);
      
      // 일주일 이상 지난 알림 필터링
      final now = DateTime.now();
      final filteredNotifications = <dynamic>[];
      
      for (var notification in notifications) {
        try {
          final timestamp = DateTime.parse(notification['timestamp']);
          final difference = now.difference(timestamp);
          if (difference.inDays < 7) {
            filteredNotifications.add(notification);
          }
        } catch (e) {
          // 타임스탬프 파싱 실패한 알림은 제외
          print('알림 타임스탬프 파싱 실패: $e');
        }
      }
      
      // 필터링된 알림이 원본과 다르면 저장소 업데이트
      if (filteredNotifications.length != notifications.length) {
        print('만료된 알림 ${notifications.length - filteredNotifications.length}개 제거');
        await prefs.setString('notifications', jsonEncode(filteredNotifications));
      }
      
      setState(() {
        _notifications = filteredNotifications.map((n) => {
          'title': n['title'] ?? '알림',
          'body': n['body'] ?? '',
          'data': n['data'] ?? {},
          'timestamp': n['timestamp'] ?? '',
        }).toList();
        _isLoading = false;
      });
    } catch (e) {
      print('알림 불러오기 실패: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _clearAllNotifications() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('알림 전체 삭제'),
        content: const Text('모든 알림 내역을 삭제하시겠습니까?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('삭제', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('notifications', '[]');
      setState(() {
        _notifications = [];
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('모든 알림이 삭제되었습니다')),
        );
      }
    }
  }

  String _formatTimestamp(String timestamp) {
    try {
      final dateTime = DateTime.parse(timestamp);
      final now = DateTime.now();
      final difference = now.difference(dateTime);

      if (difference.inMinutes < 1) {
        return '방금 전';
      } else if (difference.inHours < 1) {
        return '${difference.inMinutes}분 전';
      } else if (difference.inDays < 1) {
        return '${difference.inHours}시간 전';
      } else if (difference.inDays < 7) {
        return '${difference.inDays}일 전';
      } else {
        return '${dateTime.month}/${dateTime.day}';
      }
    } catch (e) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('알림 내역'),
          backgroundColor: Colors.blue.shade700,
          foregroundColor: Colors.white,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('알림 내역'),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
        actions: _notifications.isNotEmpty
            ? [
                IconButton(
                  icon: const Icon(Icons.delete_sweep),
                  onPressed: _clearAllNotifications,
                  tooltip: '전체 삭제',
                ),
              ]
            : null,
      ),
      body: _notifications.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_none, size: 80, color: Colors.grey.shade300),
                  const SizedBox(height: 20),
                  Text(
                    '받은 알림이 없습니다',
                    style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _notifications.length,
              itemBuilder: (context, index) {
                final notification = _notifications[index];
                
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue.shade100, width: 1),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.shade200,
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.notifications_active, size: 20, color: Colors.blue.shade700),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              notification['title'],
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                          Text(
                            _formatTimestamp(notification['timestamp']),
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                      if (notification['body'].isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          notification['body'],
                          style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
    );
  }
}

// 완료 페이지
class CompletionPage extends StatelessWidget {
  final int count;
  
  const CompletionPage({super.key, required this.count});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: LinearGradient(colors: [Colors.blue.shade700, Colors.blue.shade900])),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(30),
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: const Icon(Icons.check, size: 80, color: Colors.green),
              ),
              const SizedBox(height: 40),
              const Text('구독 완료!', style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 16),
              Text('$count명 선수 구독', style: const TextStyle(fontSize: 18, color: Colors.white70)),
              const SizedBox(height: 60),
              const Text('선수 선발 출전 시 알림을 보내드립니다', textAlign: TextAlign.center, style: TextStyle(color: Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}
