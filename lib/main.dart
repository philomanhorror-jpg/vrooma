import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseBootstrap.initialize();
  runApp(const CarSpotterApp());
}

class SupabaseBootstrap {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;

  static Future<void> initialize() async {
    if (!isConfigured) return;

    await Supabase.initialize(url: url, anonKey: anonKey);
  }

  static SupabaseClient? get client {
    if (!isConfigured) return null;
    return Supabase.instance.client;
  }
}

String formatSpotTimestamp(DateTime timestamp) {
  return '${timestamp.day.toString().padLeft(2, '0')}.${timestamp.month.toString().padLeft(2, '0')}.${timestamp.year}';
}

const _mint = Color(0xFF5FD6BE);
const _deepMint = Color(0xFF137C70);
const _ink = Color(0xFF142522);
const _softMint = Color(0xFFE8FAF5);
const _mist = Color(0xFFF6FBF9);
const _coral = Color(0xFFFF7A66);

class CarSpotterApp extends StatelessWidget {
  const CarSpotterApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _mint,
      primary: _deepMint,
      secondary: _coral,
      surface: Colors.white,
    );

    return MaterialApp(
      title: 'Vrooma Car Spotter',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: colorScheme,
        useMaterial3: true,
        scaffoldBackgroundColor: _mist,
        textTheme: ThemeData.light().textTheme.apply(
          bodyColor: _ink,
          displayColor: _ink,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          foregroundColor: _ink,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: _ink,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shadowColor: _deepMint.withValues(alpha: 0.12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: _deepMint.withValues(alpha: 0.08)),
          ),
          margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _deepMint, width: 1.4),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: _deepMint.withValues(alpha: 0.18)),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _deepMint,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: _deepMint,
            side: BorderSide(color: _deepMint.withValues(alpha: 0.35)),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: _softMint,
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(fontWeight: FontWeight.w700),
          ),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            return IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? _deepMint
                  : Colors.grey.shade600,
            );
          }),
        ),
      ),
      home: const AppRoot(),
    );
  }
}

class UserProfile {
  final String id;
  final String username;
  final String email;
  final String password;
  final String token;

  UserProfile({
    this.id = '',
    required this.username,
    required this.email,
    this.password = '',
    this.token = '',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'username': username,
    'email': email,
    if (password.isNotEmpty) 'password': password,
    if (token.isNotEmpty) 'token': token,
  };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String? ?? '',
      username: json['username'] as String,
      email: json['email'] as String,
      password: json['password'] as String? ?? '',
      token: json['token'] as String? ?? '',
    );
  }
}

class VroomaApi {
  static const baseUrl = String.fromEnvironment('API_BASE_URL');

  static bool get isConfigured => baseUrl.isNotEmpty;

  static Future<UserProfile> register({
    required String username,
    required String email,
    required String password,
  }) {
    return _authRequest('/auth/register', {
      'username': username,
      'email': email,
      'password': password,
    });
  }

  static Future<UserProfile> login({
    required String email,
    required String password,
  }) {
    return _authRequest('/auth/login', {'email': email, 'password': password});
  }

  static Future<void> deleteAccount(String token) async {
    await _delete('/auth/account', token: token);
  }

  static Future<List<Spot>> fetchPosts(String token) async {
    final response = await _get('/posts', token: token);
    final posts = response['posts'] as List? ?? [];
    return posts
        .map((post) => Spot.fromJson(post as Map<String, dynamic>))
        .toList();
  }

  static Future<Spot> createPost({
    required String token,
    required Spot spot,
  }) async {
    final media = <Map<String, String>>[];
    for (final item in spot.media) {
      final bytes = await File(item.path).readAsBytes();
      media.add({
        'type': item.type,
        'mimeType': item.isVideo ? 'video/mp4' : 'image/jpeg',
        'dataBase64': base64Encode(bytes),
      });
    }

    final response = await _post('/posts', {
      'brand': spot.brand,
      'model': spot.model,
      'location': spot.location,
      'description': spot.description,
      'media': media,
    }, token: token);

    return Spot.fromJson(response['post'] as Map<String, dynamic>);
  }

  static Future<void> deletePost({
    required String token,
    required String spotId,
  }) async {
    await _delete('/posts/$spotId', token: token);
  }

  static Future<List<Club>> fetchClubs(String token) async {
    final response = await _get('/clubs', token: token);
    final clubs = response['clubs'] as List? ?? [];
    return clubs
        .map((club) => Club.fromJson(club as Map<String, dynamic>))
        .toList();
  }

  static Future<Club> createClub({
    required String token,
    required Club club,
  }) async {
    final response = await _post('/clubs', {
      'name': club.name,
      'description': club.description,
      'brand': club.brand,
      'model': club.model,
    }, token: token);

    return Club.fromJson(response['club'] as Map<String, dynamic>);
  }

  static Future<void> joinClub({
    required String token,
    required String clubId,
  }) async {
    await _post('/clubs/$clubId/join', <String, dynamic>{}, token: token);
  }

  static Future<void> leaveClub({
    required String token,
    required String clubId,
  }) async {
    await _delete('/clubs/$clubId/leave', token: token);
  }

  static Future<UserProfile> _authRequest(
    String path,
    Map<String, String> body,
  ) async {
    final response = await _post(path, body);
    final user = response['user'] as Map<String, dynamic>;
    return UserProfile(
      id: user['id'] as String? ?? '',
      username: user['username'] as String,
      email: user['email'] as String,
      token: response['token'] as String? ?? '',
    );
  }

  static Future<Map<String, dynamic>> _get(
    String path, {
    required String token,
  }) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse('$baseUrl$path'));
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      return _readResponse(await request.close());
    } on SocketException {
      throw VroomaApiException('Server nicht erreichbar.');
    } finally {
      client.close();
    }
  }

  static Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body, {
    String? token,
  }) async {
    final client = HttpClient();
    try {
      final request = await client.postUrl(Uri.parse('$baseUrl$path'));
      request.headers.contentType = ContentType.json;
      if (token != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      request.write(jsonEncode(body));
      return _readResponse(await request.close());
    } on SocketException {
      throw VroomaApiException('Server nicht erreichbar.');
    } finally {
      client.close();
    }
  }

  static Future<void> _delete(String path, {required String token}) async {
    final client = HttpClient();
    try {
      final request = await client.deleteUrl(Uri.parse('$baseUrl$path'));
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      await _readResponse(await request.close());
    } on SocketException {
      throw VroomaApiException('Server nicht erreichbar.');
    } finally {
      client.close();
    }
  }

  static Future<Map<String, dynamic>> _readResponse(
    HttpClientResponse response,
  ) async {
    final responseBody = await response.transform(utf8.decoder).join();
    final decoded = responseBody.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(responseBody) as Map<String, dynamic>;

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw VroomaApiException(decoded['error'] as String? ?? 'Serverfehler.');
    }

    return decoded;
  }
}

class VroomaApiException implements Exception {
  final String message;

  VroomaApiException(this.message);

  @override
  String toString() => message;
}

class SpotMedia {
  final String path;
  final String type;

  SpotMedia({required this.path, required this.type});

  bool get isVideo => type == 'video';
  bool get isRemote =>
      path.startsWith('http://') || path.startsWith('https://');

  Map<String, dynamic> toJson() => {'path': path, 'type': type};

  factory SpotMedia.fromJson(Map<String, dynamic> json) {
    return SpotMedia(
      path: json['path'] as String,
      type: json['type'] as String? ?? 'image',
    );
  }
}

class Spot {
  final String id;
  final String brand;
  final String model;
  final String location;
  final String description;
  final List<SpotMedia> media;
  final String author;
  final DateTime timestamp;

  Spot({
    required this.id,
    required this.brand,
    required this.model,
    required this.location,
    required this.description,
    required this.media,
    required this.author,
    required this.timestamp,
  });

  String get imagePath => media.isEmpty ? '' : media.first.path;

  Map<String, dynamic> toJson() => {
    'id': id,
    'brand': brand,
    'model': model,
    'location': location,
    'description': description,
    'media': media.map((item) => item.toJson()).toList(),
    'imagePath': imagePath,
    'author': author,
    'timestamp': timestamp.toIso8601String(),
  };

  factory Spot.fromJson(Map<String, dynamic> json) {
    final timestamp = DateTime.parse(json['timestamp'] as String);
    final mediaJson = json['media'];
    final media = mediaJson is List
        ? mediaJson
              .map((item) => SpotMedia.fromJson(item as Map<String, dynamic>))
              .toList()
        : <SpotMedia>[];
    final oldImagePath = json['imagePath'] as String? ?? '';

    return Spot(
      id:
          json['id'] as String? ??
          '${json['author'] as String? ?? 'unknown'}-${timestamp.microsecondsSinceEpoch}',
      brand: json['brand'] as String,
      model: json['model'] as String? ?? '',
      location: json['location'] as String,
      description: json['description'] as String,
      media: media.isNotEmpty
          ? media
          : [
              if (oldImagePath.isNotEmpty)
                SpotMedia(path: oldImagePath, type: 'image'),
            ],
      author: json['author'] as String,
      timestamp: timestamp,
    );
  }
}

class Club {
  final String id;
  final String name;
  final String description;
  final String brand;
  final String model;
  final String creator;
  final List<String> members;

  Club({
    required this.id,
    required this.name,
    required this.description,
    required this.brand,
    required this.model,
    required this.creator,
    required this.members,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'brand': brand,
    'model': model,
    'creator': creator,
    'members': members,
  };

  factory Club.fromJson(Map<String, dynamic> json) {
    return Club(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String,
      brand: json['brand'] as String,
      model: json['model'] as String,
      creator: json['creator'] as String,
      members: List<String>.from(json['members'] as List),
    );
  }
}

class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  static const _accountKey = 'vrooma_account';
  static const _feedKey = 'vrooma_feed';
  static const _clubsKey = 'vrooma_clubs';

  bool _isLoading = true;
  UserProfile? _storedAccount;
  UserProfile? _currentUser;
  List<Spot> _feed = [];
  List<Club> _clubs = [];
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadAppState();
  }

  Future<void> _loadAppState() async {
    final prefs = await SharedPreferences.getInstance();
    final accountJson = prefs.getString(_accountKey);
    final feedJson = prefs.getStringList(_feedKey) ?? [];
    final clubsJson = prefs.getStringList(_clubsKey) ?? [];

    setState(() {
      _storedAccount = accountJson != null
          ? UserProfile.fromJson(
              jsonDecode(accountJson) as Map<String, dynamic>,
            )
          : null;
      _currentUser = VroomaApi.isConfigured
          ? (_storedAccount?.token.isNotEmpty ?? false ? _storedAccount : null)
          : _storedAccount;
      _feed = feedJson
          .map(
            (spot) => Spot.fromJson(jsonDecode(spot) as Map<String, dynamic>),
          )
          .toList();
      _clubs = clubsJson
          .map(
            (club) => Club.fromJson(jsonDecode(club) as Map<String, dynamic>),
          )
          .toList();
      _isLoading = false;
    });

    if (VroomaApi.isConfigured && _currentUser?.token.isNotEmpty == true) {
      await _refreshRemoteContent();
    }
  }

  Future<void> _storeSession(UserProfile account) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accountKey, jsonEncode(account.toJson()));
    setState(() {
      _storedAccount = account;
      _currentUser = account;
      _selectedIndex = 0;
    });
  }

  Future<void> _register(UserProfile account) async {
    if (!VroomaApi.isConfigured) {
      await _storeSession(account);
      return;
    }

    final registeredAccount = await VroomaApi.register(
      username: account.username,
      email: account.email,
      password: account.password,
    );
    await _storeSession(registeredAccount);
    await _refreshRemoteContent(registeredAccount);
  }

  Future<void> _refreshRemoteContent([UserProfile? account]) async {
    final activeAccount = account ?? _currentUser;
    if (!VroomaApi.isConfigured || activeAccount?.token.isNotEmpty != true) {
      return;
    }

    final feed = await VroomaApi.fetchPosts(activeAccount!.token);
    final clubs = await VroomaApi.fetchClubs(activeAccount.token);
    setState(() {
      _feed = feed;
      _clubs = clubs;
    });
    await _saveFeed();
    await _saveClubs();
  }

  Future<void> _signOut() async {
    final prefs = await SharedPreferences.getInstance();
    UserProfile? signedOutAccount = _storedAccount;
    if (VroomaApi.isConfigured && signedOutAccount != null) {
      signedOutAccount = UserProfile(
        id: signedOutAccount.id,
        username: signedOutAccount.username,
        email: signedOutAccount.email,
      );
      await prefs.setString(_accountKey, jsonEncode(signedOutAccount.toJson()));
    }
    setState(() {
      _currentUser = null;
      _storedAccount = signedOutAccount;
      _feed = [];
      _selectedIndex = 0;
    });
  }

  Future<void> _saveFeed() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = _feed.map((spot) => jsonEncode(spot.toJson())).toList();
    await prefs.setStringList(_feedKey, encoded);
  }

  Future<void> _saveClubs() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = _clubs.map((club) => jsonEncode(club.toJson())).toList();
    await prefs.setStringList(_clubsKey, encoded);
  }

  Future<void> _createClub(Club club) async {
    if (VroomaApi.isConfigured && _currentUser?.token.isNotEmpty == true) {
      final remoteClub = await VroomaApi.createClub(
        token: _currentUser!.token,
        club: club,
      );
      setState(() {
        _clubs.insert(0, remoteClub);
      });
      await _saveClubs();
      return;
    }

    setState(() {
      _clubs.add(club);
    });
    _saveClubs();
  }

  Future<void> _joinClub(String clubId) async {
    if (VroomaApi.isConfigured && _currentUser?.token.isNotEmpty == true) {
      await VroomaApi.joinClub(token: _currentUser!.token, clubId: clubId);
    }

    final clubIndex = _clubs.indexWhere((c) => c.id == clubId);
    if (clubIndex != -1 && _currentUser != null) {
      final club = _clubs[clubIndex];
      if (!club.members.contains(_currentUser!.username)) {
        final updatedClub = Club(
          id: club.id,
          name: club.name,
          description: club.description,
          brand: club.brand,
          model: club.model,
          creator: club.creator,
          members: [...club.members, _currentUser!.username],
        );
        setState(() {
          _clubs[clubIndex] = updatedClub;
        });
        await _saveClubs();
      }
    }
  }

  Future<void> _leaveClub(String clubId) async {
    if (VroomaApi.isConfigured && _currentUser?.token.isNotEmpty == true) {
      await VroomaApi.leaveClub(token: _currentUser!.token, clubId: clubId);
    }

    final clubIndex = _clubs.indexWhere((c) => c.id == clubId);
    if (clubIndex != -1 && _currentUser != null) {
      final club = _clubs[clubIndex];
      if (club.members.contains(_currentUser!.username)) {
        final updatedClub = Club(
          id: club.id,
          name: club.name,
          description: club.description,
          brand: club.brand,
          model: club.model,
          creator: club.creator,
          members: club.members
              .where((m) => m != _currentUser!.username)
              .toList(),
        );
        setState(() {
          _clubs[clubIndex] = updatedClub;
        });
        await _saveClubs();
      }
    }
  }

  int get _currentStreak {
    if (_currentUser == null) return 0;
    final dates =
        _feed
            .where((spot) => spot.author == _currentUser!.username)
            .map(
              (spot) => DateTime(
                spot.timestamp.year,
                spot.timestamp.month,
                spot.timestamp.day,
              ),
            )
            .toSet()
            .toList()
          ..sort();

    if (dates.isEmpty) return 0;

    var streak = 0;
    final today = DateTime.now();
    var dayToCheck = DateTime(today.year, today.month, today.day);

    for (var i = dates.length - 1; i >= 0; i--) {
      if (dates[i] == dayToCheck) {
        streak++;
        dayToCheck = dayToCheck.subtract(const Duration(days: 1));
      } else if (dates[i].isBefore(dayToCheck)) {
        if (streak > 0) break;
      }
    }

    return streak;
  }

  Future<void> _addSpot(Spot spot) async {
    if (VroomaApi.isConfigured && _currentUser?.token.isNotEmpty == true) {
      final remoteSpot = await VroomaApi.createPost(
        token: _currentUser!.token,
        spot: spot,
      );
      setState(() {
        _feed.insert(0, remoteSpot);
        _selectedIndex = 0;
      });
      await _saveFeed();
      return;
    }

    setState(() {
      _feed.insert(0, spot);
      _selectedIndex = 0;
    });
    _saveFeed();
  }

  Future<void> _deleteSpot(String spotId) async {
    if (VroomaApi.isConfigured && _currentUser?.token.isNotEmpty == true) {
      await VroomaApi.deletePost(token: _currentUser!.token, spotId: spotId);
    }

    setState(() {
      _feed.removeWhere((spot) => spot.id == spotId);
    });
    await _saveFeed();
  }

  Future<void> _deleteAccount() async {
    if (VroomaApi.isConfigured && _currentUser?.token.isNotEmpty == true) {
      await VroomaApi.deleteAccount(_currentUser!.token);
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accountKey);
    await prefs.remove(_feedKey);
    await prefs.remove(_clubsKey);

    setState(() {
      _storedAccount = null;
      _currentUser = null;
      _feed = [];
      _clubs = [];
      _selectedIndex = 0;
    });
  }

  Future<bool> _login(String email, String password) async {
    if (VroomaApi.isConfigured) {
      final account = await VroomaApi.login(email: email, password: password);
      await _storeSession(account);
      await _refreshRemoteContent(account);
      return true;
    }

    if (_storedAccount == null) return false;
    if (_storedAccount!.email.toLowerCase() == email.trim().toLowerCase() &&
        _storedAccount!.password == password) {
      setState(() {
        _currentUser = _storedAccount;
        _selectedIndex = 0;
      });
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_storedAccount == null) {
      return AuthScreen(hasAccount: false, onRegister: _register);
    }

    if (_currentUser == null) {
      return AuthScreen(
        hasAccount: true,
        onRegister: _register,
        onLogin: _login,
        onCreateNew: () async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove(_accountKey);
          setState(() {
            _storedAccount = null;
          });
        },
      );
    }

    return HomeScreen(
      currentUser: _currentUser!,
      feed: _feed,
      clubs: _clubs,
      streakCount: _currentStreak,
      selectedIndex: _selectedIndex,
      onTabSelected: (index) {
        setState(() {
          _selectedIndex = index;
        });
      },
      onRefresh: _refreshRemoteContent,
      onAddSpot: _addSpot,
      onDeleteSpot: _deleteSpot,
      onSignOut: _signOut,
      onDeleteAccount: _deleteAccount,
      onLogin: _login,
      accountExists: true,
      onRegister: _register,
      onCreateClub: _createClub,
      onJoinClub: _joinClub,
      onLeaveClub: _leaveClub,
    );
  }
}

class AuthScreen extends StatefulWidget {
  final bool hasAccount;
  final Future<void> Function(UserProfile) onRegister;
  final Future<bool> Function(String, String)? onLogin;
  final VoidCallback? onCreateNew;

  const AuthScreen({
    super.key,
    required this.hasAccount,
    required this.onRegister,
    this.onLogin,
    this.onCreateNew,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  String _username = '';
  String _email = '';
  String _password = '';
  String _confirmPassword = '';
  String? _errorMessage;
  bool _isLoading = false;

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    _formKey.currentState?.save();

    if (widget.hasAccount) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
      try {
        final success =
            await widget.onLogin?.call(_email.trim(), _password) ?? false;
        setState(() {
          _isLoading = false;
        });
        if (!success) {
          setState(() {
            _errorMessage = 'E-Mail oder Passwort falsch.';
          });
        }
      } on VroomaApiException catch (error) {
        setState(() {
          _isLoading = false;
          _errorMessage = error.message;
        });
      } catch (_) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Login fehlgeschlagen.';
        });
      }
      return;
    }

    if (_password != _confirmPassword) {
      setState(() {
        _errorMessage = 'Passwörter stimmen nicht überein.';
      });
      return;
    }

    final effectiveUsername = _username.trim().isEmpty
        ? _email.split('@').first
        : _username.trim();

    final newUser = UserProfile(
      username: effectiveUsername,
      email: _email.trim(),
      password: _password,
    );
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      await widget.onRegister(newUser);
    } on VroomaApiException catch (error) {
      setState(() {
        _errorMessage = error.message;
      });
    } catch (_) {
      setState(() {
        _errorMessage = 'Registrierung fehlgeschlagen.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.hasAccount
        ? 'Willkommen zurück'
        : 'Erstelle deinen Vrooma Account';
    final buttonText = widget.hasAccount ? 'Login' : 'Registrieren';
    return Scaffold(
      body: AppGradientBackground(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 650),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) {
                    return Opacity(
                      opacity: value,
                      child: Transform.translate(
                        offset: Offset(0, 18 * (1 - value)),
                        child: child,
                      ),
                    );
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _deepMint,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(
                              color: _deepMint.withValues(alpha: 0.22),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Text(
                          'Vrooma',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 20,
                          color: Color(0xFF63716D),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          if (!widget.hasAccount) ...[
                            TextFormField(
                              decoration: const InputDecoration(
                                labelText: 'Name (optional)',
                              ),
                              onSaved: (value) => _username = value ?? '',
                            ),
                            const SizedBox(height: 16),
                          ],
                          TextFormField(
                            decoration: const InputDecoration(
                              labelText: 'E-Mail',
                            ),
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) =>
                                value == null || !value.contains('@')
                                ? 'Gültige E-Mail eingeben'
                                : null,
                            onSaved: (value) => _email = value ?? '',
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            decoration: const InputDecoration(
                              labelText: 'Passwort',
                            ),
                            obscureText: true,
                            validator: (value) =>
                                value == null || value.length < 6
                                ? 'Mindestens 6 Zeichen'
                                : null,
                            onSaved: (value) => _password = value ?? '',
                          ),
                          if (!widget.hasAccount) ...[
                            const SizedBox(height: 16),
                            TextFormField(
                              decoration: const InputDecoration(
                                labelText: 'Passwort wiederholen',
                              ),
                              obscureText: true,
                              validator: (value) =>
                                  value == null || value.length < 6
                                  ? 'Mindestens 6 Zeichen'
                                  : null,
                              onSaved: (value) =>
                                  _confirmPassword = value ?? '',
                            ),
                          ],
                          if (_errorMessage != null) ...[
                            const SizedBox(height: 16),
                            Text(
                              _errorMessage!,
                              style: const TextStyle(color: Colors.red),
                            ),
                          ],
                          const SizedBox(height: 24),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _isLoading ? null : _submit,
                              child: _isLoading
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(buttonText),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                if (widget.hasAccount)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton(
                        onPressed: widget.onCreateNew,
                        child: const Text('Mit neuem Account starten'),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton(
                          onPressed: () {},
                          child: const Text(
                            'Falls du deinen Account nicht mehr hast, melde dich bei uns.',
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AppGradientBackground extends StatelessWidget {
  final Widget child;

  const AppGradientBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_softMint, _mist, Color(0xFFFFF7F3)],
        ),
      ),
      child: child,
    );
  }
}

class BreathingEmptyIcon extends StatefulWidget {
  final IconData icon;
  final double size;

  const BreathingEmptyIcon({super.key, required this.icon, required this.size});

  @override
  State<BreathingEmptyIcon> createState() => _BreathingEmptyIconState();
}

class _BreathingEmptyIconState extends State<BreathingEmptyIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _scale = Tween<double>(
      begin: 0.94,
      end: 1.04,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: Container(
        width: widget.size + 36,
        height: widget.size + 36,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: _deepMint.withValues(alpha: 0.14),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Icon(widget.icon, size: widget.size, color: _deepMint),
      ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  final UserProfile currentUser;
  final List<Spot> feed;
  final List<Club> clubs;
  final int streakCount;
  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  final Future<void> Function() onRefresh;
  final Future<void> Function(Spot) onAddSpot;
  final Future<void> Function(String) onDeleteSpot;
  final VoidCallback onSignOut;
  final Future<void> Function() onDeleteAccount;
  final Future<bool> Function(String, String)? onLogin;
  final bool accountExists;
  final Future<void> Function(UserProfile) onRegister;
  final Future<void> Function(Club) onCreateClub;
  final Future<void> Function(String) onJoinClub;
  final Future<void> Function(String) onLeaveClub;

  const HomeScreen({
    super.key,
    required this.currentUser,
    required this.feed,
    required this.clubs,
    required this.streakCount,
    required this.selectedIndex,
    required this.onTabSelected,
    required this.onRefresh,
    required this.onAddSpot,
    required this.onDeleteSpot,
    required this.onSignOut,
    required this.onDeleteAccount,
    required this.onLogin,
    required this.accountExists,
    required this.onRegister,
    required this.onCreateClub,
    required this.onJoinClub,
    required this.onLeaveClub,
  });

  @override
  Widget build(BuildContext context) {
    final titles = ['Feed', 'Post', 'Clubs', 'Account'];
    final pages = [
      FeedPage(
        currentUser: currentUser,
        feed: feed,
        onDeleteSpot: onDeleteSpot,
      ),
      PostPage(author: currentUser.username, onAddSpot: onAddSpot),
      ClubsPage(
        currentUser: currentUser,
        clubs: clubs,
        onCreateClub: onCreateClub,
        onJoinClub: onJoinClub,
        onLeaveClub: onLeaveClub,
      ),
      AccountPage(
        currentUser: currentUser,
        feed: feed,
        streakCount: streakCount,
        onSignOut: onSignOut,
        onDeleteAccount: onDeleteAccount,
        onDeleteSpot: onDeleteSpot,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, animation) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.15),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            );
          },
          child: Text(titles[selectedIndex], key: ValueKey(selectedIndex)),
        ),
        elevation: 0,
        actions: [
          if (selectedIndex == 0)
            IconButton(icon: const Icon(Icons.refresh), onPressed: onRefresh),
        ],
      ),
      body: AppGradientBackground(
        child: IndexedStack(index: selectedIndex, children: pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: onTabSelected,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dynamic_feed), label: 'Feed'),
          NavigationDestination(icon: Icon(Icons.add_box), label: 'Post'),
          NavigationDestination(icon: Icon(Icons.groups), label: 'Clubs'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Account'),
        ],
      ),
    );
  }
}

class FeedPage extends StatelessWidget {
  final UserProfile currentUser;
  final List<Spot> feed;
  final Future<void> Function(String) onDeleteSpot;

  const FeedPage({
    super.key,
    required this.currentUser,
    required this.feed,
    required this.onDeleteSpot,
  });

  @override
  Widget build(BuildContext context) {
    if (feed.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            BreathingEmptyIcon(icon: Icons.camera_alt_outlined, size: 76),
            SizedBox(height: 22),
            Text(
              'Der Feed ist noch leer',
              style: TextStyle(
                fontSize: 22,
                color: _ink,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 8),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 42),
              child: Text(
                'Erstelle den ersten Spot, damit andere ihn sehen können.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF63716D)),
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(top: 16, bottom: 16),
      itemCount: feed.length,
      itemBuilder: (context, index) {
        final spot = feed[index];
        return SpotCard(
          spot: spot,
          currentUser: currentUser,
          onDeleteSpot: onDeleteSpot,
          index: index,
        );
      },
    );
  }
}

class SpotCard extends StatelessWidget {
  final Spot spot;
  final UserProfile currentUser;
  final Future<void> Function(String) onDeleteSpot;
  final bool compact;
  final int index;

  const SpotCard({
    super.key,
    required this.spot,
    required this.currentUser,
    required this.onDeleteSpot,
    this.compact = false,
    this.index = 0,
  });

  bool get _canDelete => spot.author == currentUser.username;

  void _openDetail(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => SpotDetailPage(
          spot: spot,
          canDelete: _canDelete,
          onDelete: () async {
            await onDeleteSpot(spot.id);
            if (!context.mounted) return;
            Navigator.of(context).pop();
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('Post gelöscht.')));
          },
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    await onDeleteSpot(spot.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Post gelöscht.')));
  }

  @override
  Widget build(BuildContext context) {
    final previewHeight = compact ? 150.0 : 190.0;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: compact ? 320 : 380 + index * 45),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 18 * (1 - value)),
            child: child,
          ),
        );
      },
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openDetail(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (spot.media.isNotEmpty)
                Hero(
                  tag: 'spot-media-${spot.id}',
                  child: SpotMediaPreview(
                    media: spot.media.first,
                    height: previewHeight,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              Padding(
                padding: EdgeInsets.all(compact ? 12 : 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                spot.brand,
                                style: TextStyle(
                                  fontSize: compact ? 16 : 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (spot.model.isNotEmpty)
                                Text(
                                  spot.model,
                                  style: TextStyle(
                                    fontSize: compact ? 12 : 16,
                                    color: Colors.grey,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (spot.media.length > 1)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: _softMint,
                            side: BorderSide.none,
                            avatar: const Icon(Icons.collections, size: 16),
                            label: Text('${spot.media.length}'),
                          ),
                        if (_canDelete)
                          IconButton(
                            tooltip: 'Post löschen',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _delete(context),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on,
                          color: _coral,
                          size: compact ? 14 : 18,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            spot.location,
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: compact ? 12 : 14,
                            ),
                          ),
                        ),
                        Text(
                          formatSpotTimestamp(spot.timestamp),
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: compact ? 12 : 14,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      spot.description.isNotEmpty
                          ? spot.description
                          : 'Keine Beschreibung angegeben.',
                      maxLines: compact ? 2 : 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Icon(Icons.person, size: 18),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: _softMint,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            spot.author,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _deepMint,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SpotDetailPage extends StatelessWidget {
  final Spot spot;
  final bool canDelete;
  final Future<void> Function() onDelete;

  const SpotDetailPage({
    super.key,
    required this.spot,
    required this.canDelete,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${spot.brand} ${spot.model}'.trim()),
        actions: [
          if (canDelete)
            IconButton(
              tooltip: 'Post löschen',
              icon: const Icon(Icons.delete_outline),
              onPressed: onDelete,
            ),
        ],
      ),
      body: AppGradientBackground(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            if (spot.media.isEmpty)
              Container(
                height: 280,
                color: Colors.grey.shade300,
                child: const Center(
                  child: Icon(Icons.image_not_supported_outlined, size: 64),
                ),
              )
            else
              SizedBox(
                height: 360,
                child: PageView.builder(
                  itemCount: spot.media.length,
                  itemBuilder: (context, index) {
                    final preview = SpotMediaPreview(
                      media: spot.media[index],
                      height: 360,
                      width: double.infinity,
                      fit: BoxFit.contain,
                      backgroundColor: Colors.black,
                      playable: true,
                    );
                    if (index == 0) {
                      return Hero(tag: 'spot-media-${spot.id}', child: preview);
                    }
                    return preview;
                  },
                ),
              ),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) {
                return Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(0, 22 * (1 - value)),
                    child: child,
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${spot.brand} ${spot.model}'.trim(),
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            if (spot.media.length > 1)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _softMint,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${spot.media.length} Medien',
                                  style: const TextStyle(
                                    color: _deepMint,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            const Icon(Icons.location_on, color: _coral),
                            const SizedBox(width: 6),
                            Expanded(child: Text(spot.location)),
                            Text(
                              formatSpotTimestamp(spot.timestamp),
                              style: const TextStyle(color: Color(0xFF63716D)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          spot.description.isNotEmpty
                              ? spot.description
                              : 'Keine Beschreibung angegeben.',
                          style: const TextStyle(fontSize: 16),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            const Icon(Icons.person, size: 18),
                            const SizedBox(width: 6),
                            Text(
                              spot.author,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _deepMint,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SpotMediaPreview extends StatelessWidget {
  final SpotMedia media;
  final double height;
  final double width;
  final BoxFit fit;
  final Color? backgroundColor;
  final bool playable;

  const SpotMediaPreview({
    super.key,
    required this.media,
    required this.height,
    required this.width,
    required this.fit,
    this.backgroundColor,
    this.playable = false,
  });

  @override
  Widget build(BuildContext context) {
    if (media.isVideo) {
      return VideoMediaPreview(
        path: media.path,
        height: height,
        width: width,
        fit: fit,
        backgroundColor: backgroundColor,
        playable: playable,
      );
    }

    return Container(
      height: height,
      width: width,
      color: backgroundColor,
      child: media.isRemote
          ? Image.network(
              media.path,
              height: height,
              width: width,
              fit: fit,
              errorBuilder: (context, error, stackTrace) => Container(
                height: height,
                width: width,
                color: Colors.grey.shade300,
                child: const Center(child: Icon(Icons.broken_image, size: 48)),
              ),
            )
          : Image.file(
              File(media.path),
              height: height,
              width: width,
              fit: fit,
              errorBuilder: (context, error, stackTrace) => Container(
                height: height,
                width: width,
                color: Colors.grey.shade300,
                child: const Center(child: Icon(Icons.broken_image, size: 48)),
              ),
            ),
    );
  }
}

class VideoMediaPreview extends StatefulWidget {
  final String path;
  final double height;
  final double width;
  final BoxFit fit;
  final Color? backgroundColor;
  final bool playable;

  const VideoMediaPreview({
    super.key,
    required this.path,
    required this.height,
    required this.width,
    required this.fit,
    this.backgroundColor,
    required this.playable,
  });

  @override
  State<VideoMediaPreview> createState() => _VideoMediaPreviewState();
}

class _VideoMediaPreviewState extends State<VideoMediaPreview> {
  late final VideoPlayerController _controller;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    final uri = Uri.tryParse(widget.path);
    _controller = uri != null && uri.hasScheme
        ? VideoPlayerController.networkUrl(uri)
        : VideoPlayerController.file(File(widget.path));
    _controller
      ..setLooping(true)
      ..initialize()
          .then((_) {
            if (mounted) setState(() {});
          })
          .catchError((_) {
            if (mounted) setState(() => _hasError = true);
          });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _togglePlayback() {
    if (!widget.playable) return;
    if (!_controller.value.isInitialized) return;
    setState(() {
      _controller.value.isPlaying ? _controller.pause() : _controller.play();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Container(
        height: widget.height,
        width: widget.width,
        color: Colors.grey.shade300,
        child: const Center(child: Icon(Icons.videocam_off, size: 48)),
      );
    }

    if (!_controller.value.isInitialized) {
      return Container(
        height: widget.height,
        width: widget.width,
        color: widget.backgroundColor ?? Colors.grey.shade300,
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    return GestureDetector(
      onTap: widget.playable ? _togglePlayback : null,
      child: Container(
        height: widget.height,
        width: widget.width,
        color: widget.backgroundColor ?? Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FittedBox(
              fit: widget.fit,
              child: SizedBox(
                width: _controller.value.size.width,
                height: _controller.value.size.height,
                child: VideoPlayer(_controller),
              ),
            ),
            Center(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: widget.playable && _controller.value.isPlaying ? 0 : 1,
                child: const Icon(
                  Icons.play_circle_fill,
                  size: 72,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PostPage extends StatefulWidget {
  final String author;
  final Future<void> Function(Spot) onAddSpot;

  const PostPage({super.key, required this.author, required this.onAddSpot});

  @override
  State<PostPage> createState() => _PostPageState();
}

class _PostPageState extends State<PostPage> {
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();
  String _brand = '';
  String _model = '';
  String _location = '';
  String _description = '';
  List<SpotMedia> _media = [];
  bool _isSaving = false;

  Future<void> _pickImages() async {
    final results = await _picker.pickMultiImage(imageQuality: 80);
    if (results.isNotEmpty) {
      setState(() {
        _media = [
          ..._media,
          ...results.map((item) => SpotMedia(path: item.path, type: 'image')),
        ];
      });
    }
  }

  Future<void> _pickVideo() async {
    final result = await _picker.pickVideo(source: ImageSource.gallery);
    if (result != null) {
      setState(() {
        _media = [..._media, SpotMedia(path: result.path, type: 'video')];
      });
    }
  }

  void _removeMedia(int index) {
    setState(() {
      _media = [..._media]..removeAt(index);
    });
  }

  Future<void> _saveSpot() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_media.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bitte Foto oder Video auswählen.')),
      );
      return;
    }

    _formKey.currentState?.save();
    setState(() => _isSaving = true);
    final timestamp = DateTime.now();

    final spot = Spot(
      id: '${widget.author}-${timestamp.microsecondsSinceEpoch}',
      brand: _brand.trim(),
      model: _model.trim(),
      location: _location.trim(),
      description: _description.trim(),
      media: _media,
      author: widget.author,
      timestamp: timestamp,
    );

    try {
      await widget.onAddSpot(spot);
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _brand = '';
        _model = '';
        _location = '';
        _description = '';
        _media = [];
      });

      _formKey.currentState?.reset();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Spot gespeichert!')));
    } on VroomaApiException catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Post fehlgeschlagen.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.add_a_photo, color: _deepMint),
              SizedBox(width: 10),
              Text(
                'Neuen Spot posten',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, _softMint],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _deepMint.withValues(alpha: 0.14)),
              boxShadow: [
                BoxShadow(
                  color: _deepMint.withValues(alpha: 0.10),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: _media.isEmpty
                      ? const SizedBox(
                          key: ValueKey('empty-media-picker'),
                          height: 124,
                          child: Center(
                            child: BreathingEmptyIcon(
                              icon: Icons.perm_media_outlined,
                              size: 48,
                            ),
                          ),
                        )
                      : GridView.builder(
                          key: ValueKey(_media.length),
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _media.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                              ),
                          itemBuilder: (context, index) {
                            final item = _media[index];
                            return TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: 1),
                              duration: Duration(
                                milliseconds: 240 + index * 35,
                              ),
                              curve: Curves.easeOutBack,
                              builder: (context, value, child) {
                                return Transform.scale(
                                  scale: value.clamp(0.0, 1.0),
                                  child: child,
                                );
                              },
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: SpotMediaPreview(
                                      media: item,
                                      height: 96,
                                      width: 96,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  Positioned(
                                    top: 2,
                                    right: 2,
                                    child: IconButton.filledTonal(
                                      visualDensity: VisualDensity.compact,
                                      iconSize: 18,
                                      tooltip: 'Medium entfernen',
                                      onPressed: () => _removeMedia(index),
                                      icon: const Icon(Icons.close),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                if (_media.isEmpty) ...[
                  const SizedBox(height: 10),
                  const Text(
                    'Fotos oder Video hinzufügen',
                    style: TextStyle(
                      color: _deepMint,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Dein Spot wirkt direkt besser mit mehreren Blickwinkeln.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF63716D)),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickImages,
                        icon: const Icon(Icons.photo_library),
                        label: const Text('Fotos'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickVideo,
                        icon: const Icon(Icons.videocam),
                        label: const Text('Video'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Automarke',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Bitte Automarke eingeben'
                      : null,
                  onSaved: (value) => _brand = value ?? '',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Modell',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Bitte Modell eingeben'
                      : null,
                  onSaved: (value) => _model = value ?? '',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Ort des Fotos',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Bitte Ort eingeben'
                      : null,
                  onSaved: (value) => _location = value ?? '',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Beschreibung',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 4,
                  onSaved: (value) => _description = value ?? '',
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _isSaving ? null : _saveSpot,
                    child: _isSaving
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Spot posten'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ClubsPage extends StatefulWidget {
  final UserProfile currentUser;
  final List<Club> clubs;
  final Future<void> Function(Club) onCreateClub;
  final Future<void> Function(String) onJoinClub;
  final Future<void> Function(String) onLeaveClub;

  const ClubsPage({
    super.key,
    required this.currentUser,
    required this.clubs,
    required this.onCreateClub,
    required this.onJoinClub,
    required this.onLeaveClub,
  });

  @override
  State<ClubsPage> createState() => _ClubsPageState();
}

class _ClubsPageState extends State<ClubsPage> {
  final _formKey = GlobalKey<FormState>();
  String _name = '';
  String _description = '';
  String _brand = '';
  String _model = '';
  bool _isCreating = false;
  bool _isSavingClub = false;

  List<Club> get _defaultClubs => [
    Club(
      id: 'berlin-racers',
      name: 'Berlin Street Racers',
      description: 'Top Autos aus Berlin.',
      brand: 'BMW',
      model: 'M3',
      creator: 'system',
      members: [],
    ),
    Club(
      id: 'weekend-supercars',
      name: 'Weekend Supercars',
      description: 'Sportwagen und Tuning.',
      brand: 'Porsche',
      model: '911',
      creator: 'system',
      members: [],
    ),
    Club(
      id: 'retro-classics',
      name: 'Retro Classics',
      description: 'Alte Helden, neuer Glanz.',
      brand: 'Mercedes',
      model: 'W123',
      creator: 'system',
      members: [],
    ),
  ];

  Future<void> _createClub() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    _formKey.currentState?.save();
    setState(() => _isSavingClub = true);

    final newClub = Club(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: _name.trim(),
      description: _description.trim(),
      brand: _brand.trim(),
      model: _model.trim(),
      creator: widget.currentUser.username,
      members: [widget.currentUser.username],
    );

    try {
      await widget.onCreateClub(newClub);
      if (!mounted) return;
      setState(() {
        _isCreating = false;
        _isSavingClub = false;
        _name = '';
        _description = '';
        _brand = '';
        _model = '';
      });
      _formKey.currentState?.reset();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Club erstellt!')));
    } on VroomaApiException catch (error) {
      if (!mounted) return;
      setState(() => _isSavingClub = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSavingClub = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Club fehlgeschlagen.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final allClubs = VroomaApi.isConfigured
        ? widget.clubs
        : [..._defaultClubs, ...widget.clubs];
    final myClubs = allClubs
        .where((c) => c.members.contains(widget.currentUser.username))
        .toList();

    return _isCreating
        ? SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Neuen Club erstellen',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Club Name',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Name erforderlich'
                            : null,
                        onSaved: (value) => _name = value ?? '',
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Beschreibung',
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 2,
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Beschreibung erforderlich'
                            : null,
                        onSaved: (value) => _description = value ?? '',
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Auto-Marke',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Marke erforderlich'
                            : null,
                        onSaved: (value) => _brand = value ?? '',
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Auto-Modell',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Modell erforderlich'
                            : null,
                        onSaved: (value) => _model = value ?? '',
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton(
                              onPressed: _isSavingClub ? null : _createClub,
                              child: _isSavingClub
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text('Erstellen'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _isSavingClub
                                  ? null
                                  : () => setState(() => _isCreating = false),
                              child: const Text('Abbrechen'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        : ListView(
            padding: const EdgeInsets.symmetric(vertical: 16),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Clubs',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text('Meine Clubs:'),
                    if (myClubs.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Du bist noch keinem Club beigetreten.',
                          style: TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (myClubs.isNotEmpty) ...[
                ...myClubs.map((club) {
                  return Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      title: Text(
                        club.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(
                            club.description,
                            style: const TextStyle(fontSize: 12),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${club.brand} ${club.model}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.logout),
                        tooltip: 'Austreten',
                        onPressed: () => widget.onLeaveClub(club.id),
                      ),
                    ),
                  );
                }),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                child: FilledButton.icon(
                  onPressed: () => setState(() => _isCreating = true),
                  icon: const Icon(Icons.add),
                  label: const Text('Neuen Club erstellen'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    const Text(
                      'Alle verfügbaren Clubs:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ...allClubs.map((club) {
                final isMember = club.members.contains(
                  widget.currentUser.username,
                );
                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    title: Text(
                      club.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Text(
                          club.description,
                          style: const TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${club.brand} ${club.model} • ${club.members.length} Mitglieder',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                    trailing: isMember
                        ? const Icon(Icons.check_circle, color: Colors.green)
                        : FilledButton(
                            onPressed: () => widget.onJoinClub(club.id),
                            child: const Text('Joinen'),
                          ),
                  ),
                );
              }),
            ],
          );
  }
}

class AccountPage extends StatefulWidget {
  final UserProfile currentUser;
  final List<Spot> feed;
  final int streakCount;
  final VoidCallback onSignOut;
  final Future<void> Function() onDeleteAccount;
  final Future<void> Function(String) onDeleteSpot;

  const AccountPage({
    super.key,
    required this.currentUser,
    required this.feed,
    required this.streakCount,
    required this.onSignOut,
    required this.onDeleteAccount,
    required this.onDeleteSpot,
  });

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  bool _isDeletingAccount = false;

  Future<void> _confirmDeleteAccount() async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Account löschen?'),
          content: const Text(
            'Dein Account und deine Server-Daten werden dauerhaft gelöscht.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Löschen'),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true) return;

    setState(() {
      _isDeletingAccount = true;
    });

    try {
      await widget.onDeleteAccount();
    } on VroomaApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Account konnte nicht gelöscht werden.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isDeletingAccount = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final myPosts = widget.feed
        .where((spot) => spot.author == widget.currentUser.username)
        .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Mein Account',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Benutzername: ${widget.currentUser.username}',
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'E-Mail: ${widget.currentUser.email}',
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.whatshot, color: Colors.orange),
                      const SizedBox(width: 8),
                      Text(
                        'Dein Streak: ${widget.streakCount} Tage',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Meine Posts',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          if (myPosts.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: const [
                    Icon(
                      Icons.image_not_supported_outlined,
                      size: 48,
                      color: Colors.grey,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Du hast noch keine Spots gepostet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            )
          else
            ...myPosts.map((spot) {
              return SpotCard(
                spot: spot,
                currentUser: widget.currentUser,
                onDeleteSpot: widget.onDeleteSpot,
                compact: true,
              );
            }),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
            label: const Text('Abmelden'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _isDeletingAccount ? null : _confirmDeleteAccount,
            icon: _isDeletingAccount
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.delete_outline),
            label: const Text('Account löschen'),
          ),
        ],
      ),
    );
  }
}
