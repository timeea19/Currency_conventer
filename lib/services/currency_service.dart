import 'dart:convert';
import 'package:http/http.dart' as http;

class CurrencyService {
  static const String _baseUrl = 'https://open.er-api.com/v6';

  static Future<List<String>> fetchSymbols({String base = 'EUR'}) async {
    final url = Uri.parse('$_baseUrl/latest/$base');
    final res = await http.get(url);
    print('URL: $url, status: ${res.statusCode}, body: ${res.body}');
    if (res.statusCode != 200) {
      throw Exception('Failed to load symbols, status ${res.statusCode}');
    }
    final decoded = jsonDecode(res.body);
    if (decoded is! Map<String, dynamic>) throw Exception('Invalid JSON');
    final resultCode = decoded['result'] ?? decoded['result'] ?? decoded['result'];
    final rates = decoded['rates'];
    if (rates is! Map<String, dynamic>) {
      throw Exception('rates missing or invalid: ${res.body}');
    }
    final symbols = rates.keys.toList()..sort();
    return symbols;
  }

  static Future<double> convert({
    required String from,
    required String to,
    required double amount,
  }) async {
    final url = Uri.parse('$_baseUrl/latest/$from');
    final res = await http.get(url);
    if (res.statusCode != 200) {
      throw Exception('Conversion failed ${res.statusCode}');
    }
    final decoded = jsonDecode(res.body);
    if (decoded is! Map<String, dynamic>) throw Exception('Invalid convert JSON');
    final rates = decoded['rates'];
    if (rates is! Map<String, dynamic>) throw Exception('rates missing');
    final toValue = rates[to];
    if (toValue == null) throw Exception('Rate not found for $to');
    final rate = (toValue as num).toDouble();
    return rate * amount;
  }

  static Future<double> rate({
    required String from,
    required String to,
  }) async {
    final url = Uri.parse('$_baseUrl/latest/$from');
    final res = await http.get(url);
    if (res.statusCode != 200) {
      throw Exception('Rate fetch failed ${res.statusCode}');
    }
    final decoded = jsonDecode(res.body);
    if (decoded is! Map<String, dynamic>) throw Exception('Invalid rate JSON');
    final rates = decoded['rates'];
    if (rates is! Map<String, dynamic>) throw Exception('rates missing');
    final v = rates[to];
    if (v == null) throw Exception('Rate not found for $to');
    return (v as num).toDouble();
  }
}
