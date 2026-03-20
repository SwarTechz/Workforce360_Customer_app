import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Singleton WebSocket service for Company real-time events
/// Handles WORKER_MATCHED and MATCH_TIMEOUT events from the backend
class CompanySocketService {
  CompanySocketService._();

  static final instance = CompanySocketService._();

  WebSocketChannel? _channel;

  bool get isConnected => _channel != null;

  /// Stream that emits true when connected, false when disconnected
  final _connectionStatusController = StreamController<bool>.broadcast();
  Stream<bool> get connectionStatus => _connectionStatusController.stream;

  /// Event stream controller for broadcasting socket events to listeners
  final _companyEventController =
      StreamController<Map<String, dynamic>>.broadcast();

  /// Public stream that UI widgets can listen to for real-time events
  Stream<Map<String, dynamic>> get companySocketEvents =>
      _companyEventController.stream;

  /// Connect to the Company WebSocket endpoint
  /// Should be called when JobPostingPage opens
  Future<void> connect(String companyId) async {
    if (_channel != null) return; // Already connected

    try {
      _channel = WebSocketChannel.connect(
        Uri.parse(
          'wss://work-force-360.onrender.com/api/v1/company_ws/$companyId',
        ),
      );

      // Listen for incoming messages
      _channel!.stream.listen(
        (message) {
          final data = jsonDecode(message);
          _handleEvent(data);
        },
        onError: (error) {
          print('WebSocket error: $error');
          disconnect();
        },
        onDone: disconnect,
      );

      _connectionStatusController.add(true); // ✅ Notify listeners: connected
      print('✅ WebSocket connected for company: $companyId');
    } catch (e) {
      print('❌ Failed to connect WebSocket: $e');
      _channel = null;
    }
  }

  /// Internal handler for incoming WebSocket events
  void _handleEvent(Map<String, dynamic> event) {
    final type = event['type'];
    print('📨 WebSocket event received: $type');

    switch (type) {
      case 'CONNECTED':
        _companyEventController.add({
          'type': 'CONNECTED',
          'timestamp': DateTime.now().toIso8601String(),
        });
        break;

      case 'WORKER_MATCHED':
      case 'MATCH_TIMEOUT':
        _companyEventController.add(event);
        break;

      default:
        print('⚠️ Unknown event type: $type');
    }
  }

  /// Disconnect from the WebSocket
  /// Should be called when JobPostingPage is disposed
  void disconnect() {
    if (_channel != null) {
      _channel!.sink.close();
      _channel = null;
      _connectionStatusController.add(false); // 🔴 Notify listeners: disconnected
      print('❌ WebSocket disconnected');
    }
  }

  /// Clean up resources (for app shutdown)
  void dispose() {
    _connectionStatusController.close();
    _companyEventController.close();
    disconnect();
  }
}

