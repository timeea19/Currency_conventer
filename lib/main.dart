import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'widgets/currency_converter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CurrencyConverterApp());
}

class CurrencyConverterApp extends StatelessWidget {
  const CurrencyConverterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return MaterialApp(
            home: Scaffold(
              body: Center(
                child: Text('Firebase init error: ${snapshot.error}'),
              ),
            ),
            debugShowCheckedModeBanner: false,
          );
        }

        if (snapshot.connectionState != ConnectionState.done) {
          return MaterialApp(
            home: const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            ),
            debugShowCheckedModeBanner: false,
          );
        }

        return MaterialApp(
          title: 'Currency Converter',
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: const Color.fromARGB(255, 247, 99, 195)),
            useMaterial3: true,
            inputDecorationTheme: const InputDecorationTheme(
              border: OutlineInputBorder(),
            ),
          ),
          home: const CurrencyConverterPage(),
          debugShowCheckedModeBanner: false,
        );
      },
    );
  }
}
