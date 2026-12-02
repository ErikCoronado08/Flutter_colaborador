import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/finanzas_service.dart';

class HistorialServiciosView extends StatefulWidget {
  const HistorialServiciosView({super.key});

  @override
  State<HistorialServiciosView> createState() => _HistorialServiciosViewState();
}

class _HistorialServiciosViewState extends State<HistorialServiciosView> {
  final FinanzasService _service = FinanzasService();
  List<dynamic> _servicios = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  double _parseDouble(dynamic valor) {
    if (valor == null) return 0.0;
    if (valor is num) return valor.toDouble();
    final limpio = valor.toString().replaceAll(RegExp(r'[^0-9.-]'), '');
    return double.tryParse(limpio) ?? 0.0;
  }

  double _obtenerMontoPagadoCliente(dynamic item) {
    if (item is! Map) return 0.0;

    // Prioriza siempre el monto real pagado por el cliente sobre el precio base del catálogo
    final candidatos = [
      item['monto_pagado'],
      item['total_pagado'],
      item['monto_total'],
      item['monto_final'],
      item['monto_cliente'],
      item['pago_cliente'],
      if (item['pago'] is Map) item['pago']['monto'],
      if (item['transaccion'] is Map) item['transaccion']['monto'],
      item['monto_bruto'],
      item['monto'],
    ];

    for (final c in candidatos) {
      final parsed = _parseDouble(c);
      if (parsed > 0) return parsed;
    }
    return 0.0;
  }

  Future<void> _cargarDatos() async {
    try {
      final datos = await _service.obtenerHistorial();
      if (!mounted) return;
      setState(() {
        _servicios = datos;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Historial Operativo',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black87, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFE26112)))
          : _servicios.isEmpty
              ? const Center(
                  child: Text('No tienes servicios completados aún.', style: TextStyle(color: Colors.grey)),
                )
              : RefreshIndicator(
                  color: const Color(0xFFE26112),
                  onRefresh: _cargarDatos,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16.0),
                    itemCount: _servicios.length,
                    itemBuilder: (context, index) => _buildServiceCard(_servicios[index]),
                  ),
                ),
    );
  }

  Widget _buildServiceCard(dynamic item) {
    final formatoMoneda = NumberFormat.currency(locale: 'es_MX', symbol: '\$');
    final double montoPagado = _obtenerMontoPagadoCliente(item);
    final String montoFormateado = formatoMoneda.format(montoPagado);
    final String folioExacto = (item['folio'] ?? item['folio_servicio'] ?? '').toString();

    final String estadoRaw = (item['estado'] ?? 'liberado').toString().toLowerCase();
    final bool esRetenido = estadoRaw == 'pendiente' ||
        estadoRaw == 'retenido' ||
        estadoRaw == 'esperando_confirmacion';

    final Color colorMonto = esRetenido ? Colors.orange.shade800 : Colors.green;
    final Color colorFondoIcono = esRetenido
        ? Colors.orange.withOpacity(0.1)
        : const Color(0xFFE26112).withOpacity(0.1);

    return InkWell(
      onTap: () => Navigator.pushNamed(
        context,
        '/liquidacion',
        arguments: {
          'folio': folioExacto,
          if (item['id'] != null) 'id': item['id'].toString(),
          'monto_pagado': montoPagado,
        },
      ),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colorFondoIcono,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                esRetenido ? Icons.lock_clock : Icons.receipt_long,
                color: esRetenido ? Colors.orange.shade800 : const Color(0xFFE26112),
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['cliente'] ?? 'Cliente',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.black87),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item['servicio'] ?? 'Servicio',
                    style: const TextStyle(fontSize: 13, color: Colors.grey),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (folioExacto.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Folio: $folioExacto',
                            style: TextStyle(fontSize: 10, color: Colors.grey.shade700, fontWeight: FontWeight.bold),
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: esRetenido ? Colors.orange.shade50 : Colors.green.shade50,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          esRetenido ? 'RETENIDO' : 'LIBERADO',
                          style: TextStyle(
                            fontSize: 10,
                            color: esRetenido ? Colors.orange.shade800 : Colors.green.shade700,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  montoFormateado,
                  style: TextStyle(fontWeight: FontWeight.bold, color: colorMonto, fontSize: 16),
                ),
                const SizedBox(height: 6),
                Text(
                  item['fecha'] ?? '',
                  style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}