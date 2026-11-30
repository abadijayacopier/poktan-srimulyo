import 'package:flutter/material.dart';

class AppNotificationItem {
  final String id;
  final String title;
  final String message;
  final DateTime timestamp;
  final IconData icon;
  final Color color;
  final String? actionRoute; // 'gotani_belum', 'kloter', 'kasir', 'log', 'update'
  bool isRead;

  AppNotificationItem({
    required this.id,
    required this.title,
    required this.message,
    required this.timestamp,
    required this.icon,
    required this.color,
    this.actionRoute,
    this.isRead = false,
  });
}

/// Pusat Notifikasi untuk Ikon Lonceng di Header Beranda
class NotificationService extends ChangeNotifier {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final List<AppNotificationItem> _items = [];

  List<AppNotificationItem> get items => _items;
  int get unreadCount => _items.where((i) => !i.isRead).length;

  void addNotification({
    required String id,
    required String title,
    required String message,
    required IconData icon,
    required Color color,
    String? actionRoute,
  }) {
    final existingIdx = _items.indexWhere((e) => e.id == id);
    if (existingIdx >= 0) {
      // Perbarui pesan jika berubah tanpa menggandakan
      if (_items[existingIdx].message != message) {
        _items[existingIdx] = AppNotificationItem(
          id: id,
          title: title,
          message: message,
          timestamp: DateTime.now(),
          icon: icon,
          color: color,
          actionRoute: actionRoute,
          isRead: false,
        );
        notifyListeners();
      }
      return;
    }

    _items.insert(
      0,
      AppNotificationItem(
        id: id,
        title: title,
        message: message,
        timestamp: DateTime.now(),
        icon: icon,
        color: color,
        actionRoute: actionRoute,
      ),
    );
    if (_items.length > 50) {
      _items.removeRange(50, _items.length);
    }
    notifyListeners();
  }

  void markAsRead(String id) {
    final idx = _items.indexWhere((e) => e.id == id);
    if (idx >= 0 && !_items[idx].isRead) {
      _items[idx].isRead = true;
      notifyListeners();
    }
  }

  void markAllRead() {
    bool changed = false;
    for (final item in _items) {
      if (!item.isRead) {
        item.isRead = true;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }
}
