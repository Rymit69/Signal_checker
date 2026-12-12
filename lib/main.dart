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
  // Контрольный сервис (должен всегда работать)
  Service('Яндекс (тест связи)', 'https://ya.ru'),
  
  // Иностранные сервисы
  Service('ChatGPT', 'https://chat.openai.com'),
  Service('Claude', 'https://claude.ai'),
  Service('Midjourney', 'https://www.midjourney.com'),
  Service('YouTube', 'https://www.youtube.com'),
  Service('Instagram', 'https://www.instagram.com'),
  Service('Discord', 'https://discord.com'),
  Service('Zoom', 'https://zoom.us'),
  Service('Canva', 'https://www.canva.com'),
  Service('Figma', 'https://www.figma.com'),
  Service('Patreon', 'https://www.patreon.com'),
];

class CheckerPage extends StatefulWidget {
  const CheckerPage({super.key});
  @override
  State<CheckerPage> createState() => _CheckerPageState();
}

class _CheckerPageState extends State<CheckerPage> {
  final Map<String, int?> _latencies = {};
  final Map<String, bool> _loading = {};
  String _networkType = '—';
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _checkConnectivity();
    _checkAll();
    _refreshTimer = Timer.periodic(const Duration(seconds: 15), (_) => _checkAll());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkConnectivity() async {
    final result = await Connectivity().checkConnectivity();
    setState(() {
      _networkType = result.contains(ConnectivityResult.wifi)
          ? 'Wi-Fi'
          : result.contains(ConnectivityResult.mobile)
              ? 'Мобильная сеть'
              : 'Нет соединения';
    });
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
      // Используем HttpClient для точного контроля соединения
      final client = HttpClient();
      client.connectionTimeout = const Duration(milliseconds: 8000); // Ждем ответа максимум 8 секунд
      
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set('User-Agent', 'Mozilla/5.0 (Android) SignalChecker/1.0');
      
      final response = await request.close();
      await response.drain(); // Читаем ответ, чтобы закрыть соединение
      
      client.close();
      stopwatch.stop();
      
      return stopwatch.elapsedMilliseconds;
    } catch (_) {
      // Если ошибка (нет сети, таймаут, блокировка DPI) - возвращаем null
      stopwatch.stop();
      return null;
    }
  }

  String _displayLatency(String name) {
    if (_loading[name] == true) return '…';
    final ms = _latencies[name];
    // Если null или больше 10000 - пишем "- ms"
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
                const Icon(Icons.signal_cellular_alt, size: 20),
                const SizedBox(width: 8),
                Text('Сеть: $_networkType',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const Spacer(),
                const Text('обновление 15 с',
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
                    backgroundColor: _latencyColor(s.name).withOpacity(0.2),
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
