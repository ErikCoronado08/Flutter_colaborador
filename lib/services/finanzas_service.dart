import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

typedef HeaderMap = Map<String, String>;
typedef JsonMap = Map<String, dynamic>;

class FinanzasService {
  final String baseUrl = 'https://jobhub.utptics.com/api/colaborador';

  Future<HeaderMap> _getHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ??
        prefs.getString('auth_token') ??
        prefs.getString('access_token') ??
        '';
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<JsonMap> obtenerBilletera() async {
    final headers = await _getHeaders();
    final endpoints = ['$baseUrl/billetera-finanzas', '$baseUrl/billetera'];

    for (final url in endpoints) {
      try {
        final response = await http
            .get(Uri.parse(url), headers: headers)
            .timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final decoded = json.decode(response.body);
          if (decoded is JsonMap) {
            return decoded;
          }
        }
      } catch (_) {}
    }

    try {
      final dashResponse = await http
          .get(Uri.parse('$baseUrl/dashboard'), headers: headers)
          .timeout(const Duration(seconds: 10));

      if (dashResponse.statusCode == 200) {
        final decoded = json.decode(dashResponse.body);
        if (decoded is JsonMap) {
          final perfil = decoded['perfil'] is JsonMap ? decoded['perfil'] as JsonMap : <String, dynamic>{};
          return {
            'saldo_disponible': perfil['saldo_disponible'] ?? 0.0,
            'saldo_retenido': perfil['dinero_en_transito'] ?? 0.0,
            'transacciones': decoded['transacciones'] ?? [],
          };
        }
      }
    } catch (_) {}

    return {
      'saldo_disponible': 0.0,
      'saldo_retenido': 0.0,
      'pagos_retenidos': [],
      'pagos_liberados': [],
      'movimientos': [],
      '_offline': true,
    };
  }

  Future<bool> solicitarRetiro(double monto) async {
    try {
      final headers = await _getHeaders();
      final response = await http
          .post(
            Uri.parse('$baseUrl/billetera/retirar'),
            body: json.encode({'monto': monto}),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  Future<List<dynamic>> obtenerHistorial() async {
    try {
      final headers = await _getHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/historial-servicios'), headers: headers)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data is JsonMap) {
          return data['servicios'] ?? data['historial'] ?? data['data'] ?? [];
        }
        if (data is List) return data;
      }
    } catch (_) {}
    return [];
  }

  Future<JsonMap> obtenerDetalle(JsonMap params) async {
    final headers = await _getHeaders();
    final HeaderMap queryParams = {};

    if (params['id'] != null && params['id'].toString().isNotEmpty) {
      queryParams['id'] = params['id'].toString();
    }
    if (params['folio'] != null && params['folio'].toString().isNotEmpty) {
      queryParams['folio'] = params['folio'].toString();
    }

    final uri = Uri.parse('$baseUrl/detalle-liquidacion').replace(queryParameters: queryParams);
    final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      if (decoded is JsonMap) {
        return decoded;
      }
    }
    throw Exception('Error al cargar detalle de liquidación');
  }

  Future<String?> descargarFactura(String idFactura) async {
    try {
      final headers = await _getHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/detalle-liquidacion/descargar-pdf/$idFactura'), headers: headers)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        return response.body;
      }
    } catch (_) {}
    return null;
  }
}