import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:currency_converter_web/services/auth_service.dart';
import 'package:currency_converter_web/services/rate_alert_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/currency_service.dart';
import '../models/conversion_record.dart';
import 'package:google_fonts/google_fonts.dart';

class CurrencyConverterPage extends StatefulWidget {
  const CurrencyConverterPage({super.key});

  @override
  State<CurrencyConverterPage> createState() => _CurrencyConverterPageState();
}

class _CurrencyConverterPageState extends State<CurrencyConverterPage> {
  final TextEditingController _amountCtrl = TextEditingController(text: '100');
  List<String> _symbols = [];
  String _from = 'EUR';
  String _to = 'HUF';
  double? _rate;
  double? _result;
  bool _loading = true;
  String? _error;
  User? _user;
  final TextEditingController _thresholdCtrl = TextEditingController(text: '390');
  AlertDirection _direction = AlertDirection.below;
  RateAlertService? _alertSvc;
  bool _alertRunning = false;

  StreamSubscription<User?>? _authSub;
  final List<StreamSubscription> _firestoreSubscriptions = [];

  @override
  void initState() {
    super.initState();
    _init();
    _authSub = AuthService.authStateChanges().listen((u) {
      if (!mounted) return;
      setState(() => _user = u);
    });
  }

  Future<void> _cancelAllFirestoreListeners() async {
    for (final sub in _firestoreSubscriptions) {
      try {
        await sub.cancel();
      } catch (e) {
        debugPrint('Error cancelling subscription: $e');
      }
    }
    _firestoreSubscriptions.clear();
  }

  Future<void> _init() async {
    try {
      _symbols = await CurrencyService.fetchSymbols();
    } catch (e) {
      _error = 'Symbols load failed: $e';
    } finally {
      setState(() => _loading = false);
    }
    final current = AuthService.currentUser;
    if (current != null) {
      setState(() => _user = current);
    }
  }

  Future<void> _handleSignOut() async {
    await _cancelAllFirestoreListeners();
    await AuthService.signOut();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    for (final s in _firestoreSubscriptions) {
      s.cancel();
    }
    _firestoreSubscriptions.clear();
    _amountCtrl.dispose();
    _thresholdCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshRate() async {
    setState(() {
      _rate = null;
      _error = null;
    });
    try {
      final r = await CurrencyService.rate(from: _from, to: _to);
      setState(() => _rate = r);
      await _convert();
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  
  Future<void> _convert() async {
    final amount = double.tryParse(
      _amountCtrl.text.replaceAll(',', '.'),
    );

    if (amount == null || !amount.isFinite || amount <= 0) {
      setState(() => _error = 'Invalid amount');
      return;
    }

    setState(() {
      _result = null;
      _error = null;
    });

    try {
      final res = await CurrencyService.convert(
        from: _from,
        to: _to,
        amount: amount,
      );

      if (!mounted) return;

      setState(() => _result = res);

      final user = AuthService.currentUser;

      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Conversion completed. Log in to save!'),
          ),
        );
        return;
      }

      try {
        await FirebaseFirestore.instance
            .collection('conversions')
            .add({
          'from': _from,
          'to': _to,
          'amount': amount,
          'result': res,
          'rate': _rate ?? (res / amount),
          'createdAt': FieldValue.serverTimestamp(),
          'timestamp': FieldValue.serverTimestamp(),
          'uid': user.uid,
          'email': user.email,
        });

      } catch (e) {
        debugPrint('Saving conversion failed: $e');

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Conversion completed, but saving failed: $e'),
            ),
          );
        }
      }

    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final spacing = 12.0;
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 230, 255, 255),
      appBar: AppBar(
        elevation: 2,
        centerTitle: true,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color.fromARGB(255, 131, 212, 168), Color.fromARGB(255, 54, 246, 118)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        title: Text(
          'Currency Converter\u{1F4B0}',
            style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
            color:Color.fromARGB(255, 0, 0, 0)
          ),
          ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: _user == null
                ? TextButton(
                    onPressed: () async {
                      try {
                        await AuthService.signInWithGoogle();
                      } catch (e) {
                        debugPrint('Sign-in error: $e');
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Sign-in error: $e')),
                        );
                      }
                    },
                    style: TextButton.styleFrom(
                      minimumSize: const Size(120, 48),
                      backgroundColor: const Color.fromARGB(255, 23, 93, 255),
                    ),
                    child: const Text('Log in',
                        style: TextStyle(color: Color.fromARGB(255, 255, 255, 255))),
                  )
                : TextButton(
                    onPressed: () async {
                      await AuthService.signOut();
                    },
                    style: TextButton.styleFrom(
                      minimumSize: const Size(120, 48),
                      backgroundColor: const Color.fromARGB(255, 23, 93, 255),
                    ),
                    child: Text('Log out (${_user!.email})',
                        style: const TextStyle(color: Color.fromARGB(255, 255, 255, 255))),
                  ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth > 700;
                  final leftColumn = <Widget>[
                    _buildAmountField(),
                    const SizedBox(height: 10),
                    _buildDropdown(
                      label: 'Source currency',
                      value: _from,
                      onChanged: (v) => setState(() {
                        _from = v!;
                      }),
                    ),
                    const SizedBox(height: 10),
                    _buildDropdown(
                      label: 'Target currency',
                      value: _to,
                      onChanged: (v) => setState(() {
                        _to = v!;
                      }),
                    ),
                    const SizedBox(height: 12),
                    _buildActions(),
                    const SizedBox(height: 12),
                    _buildResult(),
                    const SizedBox(height: 12),
                    _buildAlertControls(),
                  ];

                  final rightColumn = <Widget>[
                    _buildRecentConversions(),
                  ];

                  if (isWide) {
                    return SingleChildScrollView(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: leftColumn
                                  .map((w) => Padding(
                                        padding: EdgeInsets.only(bottom: spacing),
                                        child: w,
                                      ))
                                  .toList(),
                            ),
                          ),
                          const SizedBox(width: 24),
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: 420),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: rightColumn
                                  .map((w) => Padding(
                                        padding: EdgeInsets.only(bottom: spacing),
                                        child: w,
                                      ))
                                  .toList(),
                            ),
                          ),
                        ],
                      ),
                    );
                  } else {
                    final combined = <Widget>[
                      ...leftColumn,
                      const SizedBox(height: 8),
                      const Divider(),
                      ...rightColumn,
                    ];

                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: combined
                            .map((w) => Padding(
                                  padding: EdgeInsets.only(bottom: spacing),
                                  child: w,
                                ))
                            .toList(),
                      ),
                    );
                  }
                },
              ),
            ),
    );
  }

  Widget _buildAmountField() {
    return TextField(
      controller: _amountCtrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(
        labelText: 'Amount',
        hintText: 'E.g. 100',
      ),
      onSubmitted: (_) => _convert(),
    );
  }

  Widget _buildDropdown({
    required String label,
    required String value,
    required ValueChanged<String?> onChanged,
  }) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          items: _symbols
              .map((s) => DropdownMenuItem(
                    value: s,
                    child: Text(s),
                  ))
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildActions() {
    final greenStyle = ElevatedButton.styleFrom(
      backgroundColor: Colors.lightGreen,
      foregroundColor: Colors.black87, // szöveg és ikon színe
   );
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        ElevatedButton.icon(
          style: greenStyle,
          onPressed: _refreshRate,
          icon: const Icon(Icons.refresh),
          label: const Text('Update exchange rates'),
        ),
        ElevatedButton.icon(
          style: greenStyle,
          onPressed: _convert,
          icon: const Icon(Icons.swap_horiz),
          label: const Text('Convert and save'),
        ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.lightGreen.shade700,
            side: BorderSide(color: Colors.lightGreen.shade700),
          ),
          onPressed: () {
            final tmp = _from;
            setState(() {
              _from = _to;
              _to = tmp;
            });
            _refreshRate();
          },
          icon: const Icon(Icons.swap_vert),
          label: const Text('Swap source/target'),
        ),
      ],
    );
  }

  Widget _buildAlertControls() {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 10),
      Text('Alerts: ', style: GoogleFonts.poppins(fontWeight: FontWeight.w600,letterSpacing: 0.5,fontSize: 18)),
      const SizedBox(height: 10),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          SizedBox(
            width: 160,
            child: TextField(
              controller: _thresholdCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Threshold (e.g. 390)',
              ),
            ),
          ),
          DropdownButton<AlertDirection>(
            value: _direction,
            onChanged: (v) => setState(() => _direction = v!),
            items: const [
              DropdownMenuItem(value: AlertDirection.below, child: Text('below')),
              DropdownMenuItem(value: AlertDirection.above, child: Text('above')),
            ],
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.lightGreen,
              foregroundColor: Colors.black87,
            ),
            onPressed: () async {
              final thr = double.tryParse(_thresholdCtrl.text.replaceAll(',', '.'));
              if (thr == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Invalid threshold value')),
                );
                return;
              }
              _alertSvc?.stop();
              _alertSvc = RateAlertService(RateAlertConfig(
                from: _from,
                to: _to,
                threshold: thr,
                direction: _direction,
                interval: const Duration(seconds: 30), 
              ))
                ..onRate = (r) {
                };
              await _alertSvc!.start(context);
              setState(() => _alertRunning = true);

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Alert started: $_from → $_to, threshold $thr (${_direction == AlertDirection.below ? 'below' : 'above'})')),
              );
            },
            icon: const Icon(Icons.notifications_active),
            label: const Text('Start alert'),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.lightGreen.shade700,
              side: BorderSide(color: Colors.lightGreen.shade700),
            ),
            onPressed: _alertSvc == null ? null : () {
              _alertSvc?.stop();
              setState(() => _alertRunning = false);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Alert stopped')),
              );
            },
            icon: const Icon(Icons.notifications_off),
            label: const Text('Stop alert'),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        _alertRunning
            ? 'Alert active: $_from → $_to (checked every 30 seconds)'
            : 'No active alert',
        style: const TextStyle(color: Colors.grey),
      ),
      const SizedBox(height: 4),
    ],
  );
}

  Widget _buildResult() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 4,
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: _result == null
              ? Text('No results yet', style: GoogleFonts.poppins(color: Colors.grey[700]))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Result', style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[600])),
                    const SizedBox(height: 6),
                    Text('${_result!.toStringAsFixed(2)} $_to', style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w700)),
                  ],
                ),
        ),
      ),
    );
  }

  Future<void> _confirmAndDelete(BuildContext context, String docId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm deletion'),
        content: const Text('Are you sure you want to delete this conversion?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Delete')),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      await FirebaseFirestore.instance.collection('conversions').doc(docId).delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Conversion deleted')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Deletion failed: $e')),
        );
      }
    }
  }

  Widget _buildRecentConversions() {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Recent conversions', style: GoogleFonts.poppins(fontWeight: FontWeight.w600,letterSpacing: 0.5,fontSize: 18)),
      const SizedBox(height: 8),
      SizedBox(
        height: 300,
        child: Builder(
          builder: (context) {
            if (_user == null) {
              return const Center(child: Text('Please log in to view your saved conversions.'));
            }
            final userQuery = FirebaseFirestore.instance
                .collection('conversions')
                .where('uid', isEqualTo: _user!.uid)
                .orderBy('createdAt', descending: true)
                .limit(20)
                .snapshots();

            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: userQuery,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('Error loading conversions.'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data!.docs;
                if (docs.isEmpty) {
                  return const Center(child: Text('No saved conversions yet.'));
                }
                return ListView.separated(
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final m = docs[i].data();
                    final from = m['from'] as String?;
                    final to = m['to'] as String?;
                    final amount = (m['amount'] as num?)?.toDouble();
                    final result = (m['result'] as num?)?.toDouble();
                    final rate = (m['rate'] as num?)?.toDouble();
                    final rawCreated = m['createdAt'];
                    DateTime? createdAt;
                    if (rawCreated is Timestamp) {
                      createdAt = rawCreated.toDate();
                    } else if (rawCreated is String) {
                      createdAt = DateTime.tryParse(rawCreated);
                    }
                    return ListTile(
                      title: Text('${amount ?? '-'} ${from ?? '-'} → ${result ?? '-'} ${to ?? '-'}'),
                      subtitle: Text('Exchange rate: ${rate ?? '-'} • Date: ${createdAt ?? '-'}'),
                      leading: const Icon(Icons.history),
                      trailing: IconButton(
                        tooltip: 'Delete',
                        icon: const Icon(Icons.delete, color: Colors.redAccent),
                        onPressed: () => _confirmAndDelete(context, docs[i].id),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    ],
  );
}
}