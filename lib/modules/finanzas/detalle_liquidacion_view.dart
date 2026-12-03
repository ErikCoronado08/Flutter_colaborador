import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../services/finanzas_service.dart';
import '../../services/api_service.dart';

class DetalleLiquidacionView extends StatefulWidget {
  const DetalleLiquidacionView({super.key});

  @override
  State<DetalleLiquidacionView> createState() => _DetalleLiquidacionViewState();
}

class _DetalleLiquidacionViewState extends State<DetalleLiquidacionView> {
  bool _isLoading = true;
  Map<String, dynamic>? _datos;
  Map<String, dynamic>? _argsBusqueda;
  final formatoMoneda = NumberFormat.currency(locale: 'es_MX', symbol: '\$');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_argsBusqueda == null) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args != null && args is Map<String, dynamic>) {
        _argsBusqueda = args;
        _cargarDetalle();
      } else {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _cargarDetalle() async {
    if (_argsBusqueda == null) return;
    try {
      final data = await FinanzasService().obtenerDetalle(_argsBusqueda!);
      if (!mounted) return;
      setState(() {
        _datos = data;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  double _parseMonto(dynamic valor) {
    if (valor == null) return 0.0;
    if (valor is num) return valor.toDouble();
    final limpio = valor.toString().replaceAll(RegExp(r'[^0-9.-]'), '');
    return double.tryParse(limpio) ?? 0.0;
  }

  String _formatearEstadoVisible(String estadoRaw) {
    final lower = estadoRaw.trim().toLowerCase();
    if (lower == 'pendiente' || lower == 'retenido') {
      return 'RETENIDO';
    }
    return estadoRaw.toUpperCase();
  }

  double _obtenerMontoBrutoReal(Map<String, dynamic> liquidacion, Map<String, dynamic> desgloses) {
    final candidatos = [
      liquidacion['monto_pagado'],
      liquidacion['total_pagado'],
      liquidacion['monto_cliente'],
      desgloses['monto_pagado'],
      desgloses['monto_bruto'],
      _argsBusqueda?['monto_pagado'],
      liquidacion['monto'],
    ];

    for (final c in candidatos) {
      final parsed = _parseMonto(c);
      if (parsed > 0) return parsed;
    }
    return 0.0;
  }

  double _obtenerMontoNetoReal(Map<String, dynamic> liquidacion, double montoBrutoReal, double comision, double impuestos) {
    final netoApi = _parseMonto(liquidacion['monto_neto'] ?? liquidacion['monto']);
    final pagadoArg = _parseMonto(_argsBusqueda?['monto_pagado']);
    if (pagadoArg > netoApi && comision == 0 && impuestos == 0) {
      return pagadoArg;
    }
    if (netoApi > 0) return netoApi;
    return (montoBrutoReal - comision - impuestos).clamp(0.0, double.infinity);
  }

  Future<pw.Document> _generarPDFTicket(
    String folio,
    String fecha,
    String estado,
    String subtotal,
    String impuestos,
    String total,
  ) async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(15),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text('JOBHUB', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 2),
              pw.Text('COMPROBANTE DE OPERACION', style: const pw.TextStyle(fontSize: 10)),
              pw.SizedBox(height: 12),
              pw.Divider(borderStyle: pw.BorderStyle.dashed),
              pw.SizedBox(height: 8),

              _buildPdfRow('Folio:', folio),
              _buildPdfRow('Fecha:', fecha),
              _buildPdfRow('Estado:', estado.toUpperCase()),

              pw.SizedBox(height: 8),
              pw.Divider(borderStyle: pw.BorderStyle.dashed),
              pw.SizedBox(height: 8),

              pw.Text('DETALLE DE IMPORTES', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 8),

              _buildPdfRow('Subtotal:', '$subtotal MXN'),
              _buildPdfRow('Retenciones:', '-$impuestos MXN'),

              pw.SizedBox(height: 8),
              pw.Divider(borderStyle: pw.BorderStyle.solid),
              pw.SizedBox(height: 8),

              _buildPdfRow('TOTAL NETO:', '$total MXN', isBold: true, size: 12),

              pw.SizedBox(height: 24),
              pw.Text('Este documento es un comprobante digital.', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8)),
              pw.Text('jobhub.utptics.com', style: const pw.TextStyle(fontSize: 8)),
            ],
          );
        },
      ),
    );

    return pdf;
  }

  pw.Widget _buildPdfRow(String label, String value, {bool isBold = false, double size = 10}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: size, fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal)),
          pw.Text(value, style: pw.TextStyle(fontSize: size, fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal)),
        ],
      ),
    );
  }

  void _verFacturaTXT() async {
    if (_datos == null || _datos!['liquidacion'] == null) return;

    final liquidacion = Map<String, dynamic>.from(_datos!['liquidacion']);
    final desgloses = Map<String, dynamic>.from(liquidacion['desgloses'] ?? {});

    final double brutoReal = _obtenerMontoBrutoReal(liquidacion, desgloses);
    final double comisionVal = _parseMonto(desgloses['comision']);
    final double impuestosVal = _parseMonto(desgloses['impuestos']);
    final double netoReal = _obtenerMontoNetoReal(liquidacion, brutoReal, comisionVal, impuestosVal);

    final folio = (_datos!['factura']?['folio'] ?? liquidacion['folio_servicio'] ?? 'S/F').toString();
    final subtotal = formatoMoneda.format(brutoReal);
    final impuestos = formatoMoneda.format(impuestosVal);
    final total = formatoMoneda.format(netoReal);
    final fecha = (_datos!['factura']?['fecha'] ?? liquidacion['fecha'] ?? '').toString();
    final estado = _formatearEstadoVisible((liquidacion['estado'] ?? 'PENDIENTE').toString());

    final Color colorEstado = (estado == 'COMPLETADA' || estado == 'LIBERADO')
        ? Colors.green
        : (estado == 'CANCELADO' ? Colors.red : Colors.orange.shade800);

    final String textoParaCompartir = """
🧾 *JOBHUB - COMPROBANTE* 🧾
━━━━━━━━━━━━━━━━━━━━
*Folio:* $folio
*Fecha:* $fecha
*Estado:* $estado

*DETALLE DE IMPORTES*
----------------------------------------
Subtotal:          $subtotal MXN
Retenciones:    -$impuestos MXN
━━━━━━━━━━━━━━━━━━━━
*TOTAL NETO:*  $total MXN
━━━━━━━━━━━━━━━━━━━━
""";

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        child: Container(
          width: double.maxFinite,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 20, offset: const Offset(0, 10)),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: const Color(0xFFE26112).withOpacity(0.1), shape: BoxShape.circle),
                  child: const Icon(Icons.receipt_long, color: Color(0xFFE26112), size: 32),
                ),
                const SizedBox(height: 12),
                const Text('JOBHUB', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900, letterSpacing: 2, color: Colors.black87)),
                const Text('COMPROBANTE DE OPERACIÓN', style: TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                const SizedBox(height: 24),

                _buildTicketRow('Folio', folio),
                const SizedBox(height: 10),
                _buildTicketRow('Fecha', fecha),
                const SizedBox(height: 10),
                _buildTicketRow('Estado', estado, valueColor: colorEstado),

                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Divider(color: Colors.grey.shade300, thickness: 1),
                ),

                _buildTicketRow('Subtotal', '$subtotal MXN'),
                const SizedBox(height: 10),
                _buildTicketRow('Retenciones', '-$impuestos MXN', valueColor: Colors.red),

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Divider(thickness: 1, height: 1),
                ),

                Row(
                  children: [
                    const Text('TOTAL', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          '$total MXN',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFFE26112)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Column(
                      children: [
                        InkWell(
                          onTap: () => Share.share(textoParaCompartir, subject: 'Factura de Operación $folio'),
                          borderRadius: BorderRadius.circular(50),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(color: Colors.grey.shade100, shape: BoxShape.circle),
                            child: const Icon(Icons.share, color: Colors.black87, size: 22),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text('Compartir', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black54)),
                      ],
                    ),
                    const SizedBox(width: 36),
                    Column(
                      children: [
                        InkWell(
                          onTap: () async {
                            final pdf = await _generarPDFTicket(folio, fecha, estado, subtotal, impuestos, total);
                            await Printing.layoutPdf(
                              onLayout: (PdfPageFormat format) async => pdf.save(),
                              name: 'JobHub_Factura_$folio',
                            );
                          },
                          borderRadius: BorderRadius.circular(50),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: const BoxDecoration(
                              color: Color(0xFFE26112),
                              shape: BoxShape.circle,
                              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 4))],
                            ),
                            child: const Icon(Icons.print, color: Colors.white, size: 22),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text('Imprimir', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFE26112))),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cerrar comprobante', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTicketRow(String label, String value, {Color? valueColor}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: const TextStyle(color: Colors.grey, fontSize: 13.5, fontWeight: FontWeight.w500),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(color: valueColor ?? Colors.black87, fontSize: 13.5, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? avatarUrl = ApiService.normalizarUrl(_datos?['cliente']?['avatar']?.toString());
    final liquidacion = _datos?['liquidacion'] != null
        ? Map<String, dynamic>.from(_datos!['liquidacion'])
        : null;
    final desgloses = liquidacion?['desgloses'] != null
        ? Map<String, dynamic>.from(liquidacion!['desgloses'])
        : <String, dynamic>{};

    final String estadoRaw = (liquidacion?['estado'] ?? 'PENDIENTE').toString();
    final String estadoLower = estadoRaw.toLowerCase();
    final bool esLiberado = estadoLower == 'completada' || estadoLower == 'liberado';
    final bool esCancelado = estadoLower == 'cancelado' || estadoLower == 'cancelada';
    final bool esRetenido = !esLiberado && !esCancelado;

    final double brutoReal = liquidacion != null ? _obtenerMontoBrutoReal(liquidacion, desgloses) : 0.0;
    final double comisionVal = _parseMonto(desgloses['comision']);
    final double impuestosVal = _parseMonto(desgloses['impuestos']);
    final double netoReal = liquidacion != null ? _obtenerMontoNetoReal(liquidacion, brutoReal, comisionVal, impuestosVal) : 0.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black87, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Recibo de Operación',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFE26112)))
          : _datos == null || liquidacion == null
              ? const Center(child: Text("Error al cargar los datos del servicio"))
              : SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 18.0),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(color: Colors.grey.shade100, shape: BoxShape.circle),
                              child: ClipOval(
                                child: avatarUrl != null
                                    ? Image.network(
                                        avatarUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => const Icon(Icons.person, color: Colors.grey, size: 28),
                                      )
                                    : const Icon(Icons.person, color: Colors.grey, size: 28),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _datos!['cliente']?['nombre'] ?? 'Cliente',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Colors.black87),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _datos!['servicio']?['titulo'] ?? 'Servicio',
                                    style: const TextStyle(color: Colors.grey, fontSize: 13.5),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      if (esRetenido) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.orange.shade200),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.lock_clock, color: Colors.orange.shade800, size: 22),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Pago retenido: se sumará a tu saldo disponible cuando el cliente verifique el trabajo y sea liberado.',
                                  style: TextStyle(color: Colors.orange.shade900, fontSize: 12, fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: Colors.grey.shade200),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5))],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Detalle de liquidación',
                                    style: TextStyle(color: Colors.black87, fontSize: 17, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  (liquidacion['fecha'] ?? '').toString(),
                                  style: const TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                            const SizedBox(height: 22),

                            _buildReceiptRow(
                              'Monto Pagado por el Cliente',
                              formatoMoneda.format(brutoReal),
                              Colors.black87,
                            ),
                            const SizedBox(height: 12),
                            _buildReceiptRow(
                              'Comisión Plataforma (10%)',
                              '- ${formatoMoneda.format(comisionVal)}',
                              Colors.red,
                            ),
                            const SizedBox(height: 12),
                            _buildReceiptRow(
                              'Impuestos Retenidos (16%)',
                              '- ${formatoMoneda.format(impuestosVal)}',
                              Colors.red,
                            ),

                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 18),
                              child: Divider(thickness: 1, height: 1),
                            ),

                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    esRetenido ? 'Monto Neto Retenido' : 'Tu Ganancia Neta',
                                    style: const TextStyle(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    formatoMoneda.format(netoReal),
                                    style: TextStyle(
                                      color: esRetenido ? Colors.orange.shade800 : Colors.green,
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 26),

                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(16)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildInfoRow('Folio Operativo', (liquidacion['folio_servicio'] ?? 'N/A').toString()),
                                  const SizedBox(height: 12),
                                  _buildInfoRow('Método de pago', (_datos!['servicio']?['metodo'] ?? 'No especificado').toString()),
                                  const SizedBox(height: 12),
                                  _buildInfoRow(
                                    'Estado',
                                    esRetenido ? 'RETENIDO (En revisión)' : _formatearEstadoVisible(estadoRaw),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 22),

                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _verFacturaTXT,
                                icon: const Icon(Icons.receipt, color: Color(0xFFE26112), size: 20),
                                label: const Text(
                                  'VER TICKET DE OPERACIÓN',
                                  style: TextStyle(color: Color(0xFFE26112), fontWeight: FontWeight.bold),
                                ),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  side: const BorderSide(color: Color(0xFFE26112)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildReceiptRow(String label, String value, Color valueColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Colors.grey, fontSize: 13.5, fontWeight: FontWeight.w500),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: TextStyle(color: valueColor, fontSize: 14.5, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(color: Colors.black87, fontSize: 13, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}