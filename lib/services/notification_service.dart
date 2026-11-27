import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'dart:html' as html;

class NotificationService {
  static Future<bool> requestPermission(BuildContext context) async {
    if (!kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notifications: only Web is supported in this implementation.')),
      );
      return false;
    }

    try {
      final status = await html.Notification.requestPermission();
      final granted = status == 'granted';
      if (!granted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Notification permission was denied.')),
        );
      }
      return granted;
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to request notification permission.')),
      );
      return false;
    }
  }

  static void show(String title, String body) {
    if (!kIsWeb) return;
    try {
      html.Notification(title, body: body, icon: '/icons/Icon-192.png');
    } catch (_) {
    }
  }
}

