import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

void main() => runApp(const SignalCheckerApp());

class SignalCheckerApp extends StatelessWidget {
  const SignalCheckerApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Signal Checker',
        theme: ThemeData(primarySwatch: Colors.blue, useMaterial3: true),
        home: const CheckerPage(),
      );
}

class Service {
  final String name;
  final String url;
  const Service(this.name, this.url);
}

const services = [
  Service('Telegram', 'http://telegram.org'),
  Service('YouTube', 'https://www.youtube.com'),
  Service('Instagram', 'https://www.instagram.com'),
  Service('Discord', 'https://discord.com'),
  Service('Github', 'https://github.com'),
  Service('Twitch','https://github.com')
];

class CheckerPage extends StatefulWidget {
  const CheckerPage({super.key});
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
    
    // Слушаем изменения сети в реальном времени (вкл/выкл VPN, Wi-Fi, моб. сеть)
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
      _updateNetworkType(results);
    });

    // Первичная проверка сети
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

    // Логика приоритетов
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Проверка сигнала и задержки'),
        actions: [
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
                  color: _networkType.contains('VPN') ? Colors.blue : Colors.black,
                ),
                const SizedBox(width: 8),
                Text('Сеть: $_networkType',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _networkType.contains('VPN') ? Colors.blue : Colors.black,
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
