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
          print('📦 Raw WebSocket message received: $message');
          try {
            final data = jsonDecode(message);
            print('✅ Parsed message to JSON: $data');
            _handleEvent(data);
          } catch (e) {
            print('❌ Failed to parse message: $e');
          }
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
    final type = event['type'] as String?;
    print('📨 WebSocket event received: type=$type, full_event=$event');

    if (type == null) {
      print('⚠️ Event has no type field: $event');
      return;
    }

    switch (type) {
      case 'CONNECTED':
        print('🔗 CONNECTED event received');
        _companyEventController.add({
          'type': 'CONNECTED',
          'timestamp': DateTime.now().toIso8601String(),
        });
        break;


      case 'WORKER_ASSIGNED':
        print('✅ WORKER_ASSIGNED: job_id=${event['job_id']}, worker_id=${event['worker_id']}, worker_name=${event['worker_name']}, status=${event['status']}');
        _companyEventController.add(event);
        break;

      case 'MATCH_TIMEOUT':
        print('⏱️ MATCH_TIMEOUT received: job_id=${event['job_id']}, status=${event['status']}');
        print('⏱️ Adding MATCH_TIMEOUT event to controller: $event');
        _companyEventController.add(event);
        print('⏱️ MATCH_TIMEOUT event broadcasted to listeners');
        break;

      default:
        print('⚠️ Unknown event type: "$type", full event: $event');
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

