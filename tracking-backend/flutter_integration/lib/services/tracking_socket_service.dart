import 'package:socket_io_client/socket_io_client.dart' as io;
import '../models/tracking_models.dart';
import 'api_config.dart';

/// Manages the authenticated Socket.IO connection for live tracking,
/// order status transitions, cancellation notifications, and instant chat.
class TrackingSocketService {
  io.Socket? _socket;
  String? _joinedOrderId;
  bool _hasConnectedOnce = false;

  bool get isConnected => _socket?.connected == true;

  void connect({
    required String token,
    required String orderId,
    required void Function(TrackingInfo tracking) onTrackingUpdated,
    required void Function(Map<String, dynamic> payload) onOrderStatusUpdated,
    required void Function(Map<String, dynamic> payload) onOrderCancelled,
    required void Function(ChatMessageModel message) onChatMessage,
    void Function(Map<String, dynamic> payload)? onChatReadReceipt,
    void Function(Map<String, dynamic> payload)? onInvoiceUpdated,
    void Function(Map<String, dynamic> payload)? onSecurityCodeVerified,
    void Function()? onReconnected,
    void Function(String message)? onError,
    void Function()? onConnected,
    void Function()? onDisconnected,
  }) {
    disconnect();

    _joinedOrderId = orderId;
    _hasConnectedOnce = false;

    final socket = io.io(
      ApiConfig.socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .setAuth({'token': token})
          .enableReconnection()
          .setReconnectionAttempts(10)
          .setReconnectionDelay(1500)
          .build(),
    );

    socket.onConnect((_) {
      socket.emitWithAck('order:join', {'orderId': orderId}, ack: (res) {
        if (res is Map && res['success'] == false) {
          onError?.call((res['message'] ?? 'Failed to join order room').toString());
        }
      });
      if (_hasConnectedOnce) {
        onReconnected?.call();
      } else {
        _hasConnectedOnce = true;
      }
      onConnected?.call();
    });

    socket.onDisconnect((_) {
      onDisconnected?.call();
    });

    socket.on('tracking:updated', (data) {
      if (data is Map) {
        onTrackingUpdated(
          TrackingInfo.fromJson(Map<String, dynamic>.from(data)),
        );
      }
    });

    socket.on('order:statusUpdated', (data) {
      if (data is Map) {
        onOrderStatusUpdated(Map<String, dynamic>.from(data));
      }
    });

    socket.on('order:cancelled', (data) {
      if (data is Map) {
        onOrderCancelled(Map<String, dynamic>.from(data));
      }
    });

    socket.on('chat:message', (data) {
      if (data is Map) {
        onChatMessage(
          ChatMessageModel.fromJson(Map<String, dynamic>.from(data)),
        );
      }
    });

    socket.on('chat:readReceipt', (data) {
      if (data is Map) {
        onChatReadReceipt?.call(Map<String, dynamic>.from(data));
      }
    });

    socket.on('order:invoiceUpdated', (data) {
      if (data is Map) {
        onInvoiceUpdated?.call(Map<String, dynamic>.from(data));
      }
    });

    socket.on('order:securityCodeVerified', (data) {
      if (data is Map) {
        onSecurityCodeVerified?.call(Map<String, dynamic>.from(data));
      }
    });

    socket.on('error', (data) {
      if (data is Map && data['message'] != null) {
        onError?.call(data['message'].toString());
      }
    });

    socket.onConnectError((err) {
      onError?.call(err.toString());
    });

    _socket = socket;
    socket.connect();
  }

  void sendChatMessage(String orderId, String content) {
    _socket?.emit('chat:send', {'orderId': orderId, 'content': content});
  }

  void markChatRead(String orderId) {
    _socket?.emit('chat:read', {'orderId': orderId});
  }

  void disconnect() {
    final socket = _socket;
    if (socket != null) {
      if (_joinedOrderId != null && socket.connected) {
        socket.emit('order:leave', {'orderId': _joinedOrderId});
      }
      socket.clearListeners();
      socket.dispose();
    }
    _socket = null;
    _joinedOrderId = null;
    _hasConnectedOnce = false;
  }
}
