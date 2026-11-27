import 'dart:async';
import 'package:flutter/material.dart';
import 'notification_service.dart';
import 'currency_service.dart';

enum AlertDirection { above, below }

class RateAlertConfig {
  final String from;
  final String to;
  final double threshold;
  final AlertDirection direction;
  final Duration interval;

  const RateAlertConfig({
    required this.from,
    required this.to,
    required this.threshold,
    required this.direction,
    this.interval = const Duration(minutes: 1),
  });
}

class RateAlertService {
  final RateAlertConfig config;
  Timer? _timer;
  bool _running = false;
  void Function(double rate)? onRate; 

  RateAlertService(this.config);

  Future<void> start(BuildContext context) async {
    if (_running) return;
    final granted = await NotificationService.requestPermission(context);
    if (!granted) return;

    _running = true;
    _checkOnce();
    _timer = Timer.periodic(config.interval, (_) => _checkOnce());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _running = false;
  }

  bool get isRunning => _running;

  Future<void> _checkOnce() async {
    try {
      final rate = await CurrencyService.rate(from: config.from, to: config.to);
      onRate?.call(rate);

      final trigger = config.direction == AlertDirection.below
          ? rate < config.threshold
          : rate > config.threshold;

      if (trigger) {
        final dirText = config.direction == AlertDirection.below ? 'below' : 'above';
        NotificationService.show(
          'Exchange rate alert: ${config.from} → ${config.to}',
          'Current exchange rate: ${rate.toStringAsFixed(4)} ($dirText ${config.threshold})',
        );
      }
    } catch (_) {
    }
  }
}
