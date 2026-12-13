import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

void main() => runApp(const SignalCheckerApp());

// --- Корневой виджет для управления темой ---
class SignalCheckerApp extends StatefulWidget {
  const SignalCheckerApp({super.key});
  @override
  State<SignalCheckerApp> createState() => _SignalCheckerAppState();
}

class _SignalCheckerAppState extends State<SignalCheckerApp> {
  ThemeMode _themeMode = ThemeMode.system;

  void _changeTheme(ThemeMode newMode) {
    setState(() {
      _themeMode = newMode;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Signal Checker',
      themeMode: _themeMode,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        brightness: Brightness.light,
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.grey[50],
      ),
      darkTheme: ThemeData(
        primarySwatch: Colors.blue,
        brightness: Brightness.dark,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF121212),
      ),
      home: CheckerPage(
        themeMode: _themeMode,
        onThemeChanged: _changeTheme,
      ),
    );
  }
}

class Service {
  final String name;
  final String url;
  const Service(this.name, this.url);
}

const services = [
  Service('Яндекс', 'https://ya.ru'),
  Service('Telegram', 'http://telegram.org'),
  Service('YouTube', 'https://www.youtube.com'),
  Service('Instagram', 'https://www.instagram.com'),
  Service('Discord', 'https://discord.com'),
  Service('Github', 'https://github.com'),
  Service('Twitch','https://github.com'),
  Service('Pornhub','https://pornhub.com'),
  Service('Rule34','https://rule34.xxx')
];

// --- Основной экран ---
class CheckerPage extends StatefulWidget {
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;

  const CheckerPage({
    super.key,
    required this.themeMode,
    required this.onThemeChanged,
  });

  @override
  State<CheckerPage> createState() => _CheckerPageState();
}

class _CheckerPageState extends State<CheckerPage> {
  final Map<String, int?> _latencies = {};
  final Map<String, bool> _loading = {};
  String _networkType = 'Определение...';
  Timer? _refreshTimer;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  @override
  void initState() {
    super.initState();
    
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
      _updateNetworkType(results);
    });

    Connectivity().checkConnectivity().then(_updateNetworkType);

    _checkAll();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) => _checkAll());
  }

  void _updateNetworkType(List<ConnectivityResult> results) {
    if (!mounted) return;

    bool hasVpn = results.contains(ConnectivityResult.vpn);
    bool hasWifi = results.contains(ConnectivityResult.wifi);
    bool hasMobile = results.contains(ConnectivityResult.mobile);
    bool hasEthernet = results.contains(ConnectivityResult.ethernet);

    String type = 'Нет соединения';

    if (hasVpn) {
      if (hasWifi) {
        type = 'VPN (Wi-Fi)';
      } else if (hasMobile) {
        type = 'VPN (Мобильная сеть)';
      } else {
        type = 'VPN';
      }
    } else if (hasWifi) {
      type = 'Wi-Fi';
    } else if (hasMobile) {
      type = 'Мобильная сеть';
    } else if (hasEthernet) {
      type = 'Ethernet';
    }

    setState(() {
      _networkType = type;
    });
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    _refreshTimer?.cancel();
    super.dispose();
  }

  // Логика переключения темы по кругу
  void _cycleTheme() {
    final currentMode = widget.themeMode;
    ThemeMode nextMode;

    if (currentMode == ThemeMode.system) {
      nextMode = ThemeMode.light;
    } else if (currentMode == ThemeMode.light) {
      nextMode = ThemeMode.dark;
    } else {
      nextMode = ThemeMode.system;
    }

    widget.onThemeChanged(nextMode);
  }

  Future<void> _checkAll() async {
    for (final s in services) {
      if (mounted) setState(() => _loading[s.name] = true);
      final ms = await _measureLatency(s.url);
      if (mounted) {
        setState(() {
          _latencies[s.name] = ms;
          _loading[s.name] = false;
        });
      }
    }
  }

  Future<int?> _measureLatency(String url) async {
    final stopwatch = Stopwatch()..start();
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(milliseconds: 8000);
      
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set('User-Agent', 'Mozilla/5.0 (Android) SignalChecker/1.0');
      
      final response = await request.close();
      await response.drain();
      
      client.close();
      stopwatch.stop();
      
      return stopwatch.elapsedMilliseconds;
    } catch (_) {
      stopwatch.stop();
      return null;
    }
  }

  String _displayLatency(String name) {
    if (_loading[name] == true) return '…';
    final ms = _latencies[name];
    if (ms == null || ms > 10000) return '- ms';
    return '$ms ms';
  }

  Color _latencyColor(String name) {
    final ms = _latencies[name];
    if (ms == null || ms > 10000) return Colors.grey;
    if (ms < 500) return Colors.green;
    if (ms < 2000) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Проверка сигнала и задержки'),
        actions: [
          // Кнопка смены темы с анимацией
          IconButton(
            tooltip: 'Сменить тему',
            onPressed: _cycleTheme,
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (Widget child, Animation<double> animation) {
                return RotationTransition(
                  turns: animation,
                  child: ScaleTransition(
                    scale: animation,
                    child: child,
                  ),
                );
              },
              child: Icon(
                isDark ? Icons.dark_mode : Icons.light_mode,
                key: ValueKey<bool>(isDark),
              ),
            ),
          ),
          // Кнопка обновления
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _checkAll,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(
                  _networkType.contains('VPN') 
                      ? Icons.security 
                      : Icons.signal_cellular_alt,
                  size: 20,
                  color: _networkType.contains('VPN') ? Colors.blue : null,
                ),
                const SizedBox(width: 8),
                Text('Сеть: $_networkType',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _networkType.contains('VPN') ? Colors.blue : null,
                    )),
                const Spacer(),
                const Text('обновление 30 с',
                    style: TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.separated(
              itemCount: services.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final s = services[index];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: _latencyColor(s.name).withAlpha(50),
                    child: Icon(Icons.language, color: _latencyColor(s.name)),
                  ),
                  title: Text(s.name),
                  subtitle: Text(s.url, style: const TextStyle(fontSize: 11)),
                  trailing: _loading[s.name] == true
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          _displayLatency(s.name),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _latencyColor(s.name),
                          ),
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
