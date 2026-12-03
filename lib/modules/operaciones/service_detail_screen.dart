import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/api_service.dart';
import 'mapa_servicio_screen.dart';
import 'chat_screen.dart';

class ServiceDetailScreen extends StatefulWidget {
  final Map<String, dynamic> agendaData;

  const ServiceDetailScreen({super.key, required this.agendaData});

  @override
  State<ServiceDetailScreen> createState() => _ServiceDetailScreenState();
}

class _ServiceDetailScreenState extends State<ServiceDetailScreen> {
  int _currentStep = 0;
  bool _isLoading = false;
  late String _idServicio;

  String _tipoReporte = 'incumplimiento_servicio';
  String _prioridadReporte = 'media';
  final TextEditingController _descReporteCtrl = TextEditingController();

  final _tiposDisputa = const [
    {'value': 'conducta', 'label': 'Conducta inapropiada'},
    {'value': 'incumplimiento_servicio', 'label': 'Incumplimiento del servicio'},
    {'value': 'fraude', 'label': 'Posible fraude'},
    {'value': 'acoso', 'label': 'Acoso'},
    {'value': 'pago', 'label': 'Problema con un pago'},
    {'value': 'seguridad', 'label': 'Problema de seguridad'},
    {'value': 'otro', 'label': 'Otro'},
  ];

  final _prioridades = const [
    {'value': 'baja', 'label': 'Prioridad Baja'},
    {'value': 'media', 'label': 'Prioridad Media'},
    {'value': 'alta', 'label': 'Prioridad Alta'},
    {'value': 'urgente', 'label': '¡Urgente!'},
  ];

  @override
  void initState() {
    super.initState();
    _idServicio = widget.agendaData['id'].toString();
    _determinarPasoActual();
  }

  @override
  void dispose() {
    _descReporteCtrl.dispose();
    super.dispose();
  }

  void _determinarPasoActual() {
    String estado = (widget.agendaData['estado'] ?? '').toLowerCase();
    if (estado == 'programada') {
      _currentStep = 0;
    } else if (estado == 'confirmada' || estado == 'socio_en_camino' || estado == 'en_camino') {
      _currentStep = 1;
    } else if (estado == 'en_proceso') {
      _currentStep = 2;
    } else if (estado == 'completada' || estado == 'finalizado' || estado == 'cancelada') {
      _currentStep = 3;
    }
  }

  Future<void> _avanzarEstadoNormal(String nuevoEstado, int nextStep) async {
    setState(() => _isLoading = true);

    bool exito = await ApiService.cambiarEstadoOperativo(_idServicio, nuevoEstado);

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (exito) _currentStep = nextStep;
    });

    if (exito) {
      if (nuevoEstado == 'en_camino') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ruta iniciada. Se notificó al cliente que vas en camino.'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => MapaServicioScreen(trabajo: widget.agendaData)),
        );
      } else if (nuevoEstado == 'en_proceso') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Llegada confirmada. Ya puedes realizar el servicio y tomar la foto de evidencia.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error de conexión con el servidor. Intenta de nuevo.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _capturarYEnviarEvidencia() async {
    final ImagePicker picker = ImagePicker();
    final XFile? photo = await picker.pickImage(source: ImageSource.camera, imageQuality: 80);

    if (photo != null) {
      setState(() => _isLoading = true);
      final res = await ApiService.subirEvidencia(_idServicio, File(photo.path));

      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (res['success'] == true) _currentStep = 3;
      });

      if (res['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Evidencia enviada al chat! El cliente verificará el trabajo para liberar tu pago.'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message'] ?? 'Error al enviar la evidencia'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _mostrarModalReporte() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            bool enviando = false;

            Future<void> enviarReporte() async {
              if (_descReporteCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Por favor describe la situación'), backgroundColor: Colors.red),
                );
                return;
              }

              setStateModal(() => enviando = true);

              final payload = {
                'servicio_id': _idServicio,
                'tipo': _tipoReporte,
                'prioridad': _prioridadReporte,
                'descripcion': _descReporteCtrl.text,
              };

              bool exito = await ApiService.enviarReporte(payload);

              setStateModal(() => enviando = false);

              if (mounted) {
                Navigator.pop(context);
                if (exito) {
                  _descReporteCtrl.clear();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Tu reporte ha sido enviado. El SuperAdmin lo revisará pronto.'),
                      backgroundColor: Colors.green,
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Error al enviar el reporte. Inténtalo de nuevo.'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            }

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                left: 24,
                right: 24,
                top: 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Reportar Problema', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text('El equipo de SuperAdmin intervendrá en la disputa.', style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                  const SizedBox(height: 20),

                  const Text('Motivo del Reporte', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _tipoReporte,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                    items: _tiposDisputa.map((t) => DropdownMenuItem(value: t['value'], child: Text(t['label']!))).toList(),
                    onChanged: (val) => setStateModal(() => _tipoReporte = val!),
                  ),
                  const SizedBox(height: 16),

                  const Text('Nivel de Urgencia', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _prioridadReporte,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                    items: _prioridades.map((p) => DropdownMenuItem(value: p['value'], child: Text(p['label']!))).toList(),
                    onChanged: (val) => setStateModal(() => _prioridadReporte = val!),
                  ),
                  const SizedBox(height: 16),

                  const Text('Descripción detallada', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _descReporteCtrl,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: 'Argumenta lo sucedido. Si tienes evidencias, el admin extraerá las fotos que subiste al finalizar...',
                      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 24),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: enviando ? null : enviarReporte,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.amber.shade700,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: enviando
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : const Text('Enviar a SuperAdmin', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStepCard({
    required int stepIndex,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color activeColor,
    required Widget actionContent,
    bool isLast = false,
  }) {
    final bool isCompleted = _currentStep > stepIndex;
    final bool isActive = _currentStep == stepIndex;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Indicador vertical (círculo + línea conectora)
          SizedBox(
            width: 36,
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isCompleted
                        ? Colors.green.shade600
                        : (isActive ? activeColor : Colors.grey.shade200),
                    shape: BoxShape.circle,
                    boxShadow: isActive
                        ? [BoxShadow(color: activeColor.withOpacity(0.35), blurRadius: 8, offset: const Offset(0, 3))]
                        : null,
                  ),
                  child: Icon(
                    isCompleted ? Icons.check_rounded : icon,
                    color: (isCompleted || isActive) ? Colors.white : Colors.grey.shade500,
                    size: 17,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2.5,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: isCompleted ? Colors.green.shade400 : Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Tarjeta del paso
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isActive ? Colors.white : const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isActive
                      ? activeColor.withOpacity(0.5)
                      : (isCompleted ? Colors.green.shade200 : Colors.grey.shade200),
                  width: isActive ? 1.5 : 1,
                ),
                boxShadow: isActive
                    ? [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 12, offset: const Offset(0, 4))]
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: isActive || isCompleted ? const Color(0xFF111111) : Colors.grey.shade500,
                          ),
                        ),
                      ),
                      if (isCompleted)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Completado',
                            style: TextStyle(color: Colors.green.shade700, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        )
                      else if (isActive)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: activeColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Paso actual',
                            style: TextStyle(color: activeColor, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600, height: 1.35),
                  ),
                  if (isActive) ...[
                    const SizedBox(height: 14),
                    actionContent,
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cliente = (widget.agendaData['cliente'] ?? 'Cliente').toString();
    final clienteId = (widget.agendaData['cliente_id'] ?? '').toString();
    final servicio = (widget.agendaData['servicio'] ?? 'Servicio').toString();
    final fecha = (widget.agendaData['fecha'] ?? '').toString();
    final hora = (widget.agendaData['hora'] ?? '00:00').toString();
    final direccion = (widget.agendaData['direccion'] ?? 'Ubicación registrada del cliente').toString();
    final double progreso = (_currentStep.clamp(0, 3)) / 3.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text('Seguimiento del Servicio', style: TextStyle(color: Colors.black87, fontSize: 17, fontWeight: FontWeight.bold)),
        actions: [
          if (clienteId.isNotEmpty)
            IconButton(
              tooltip: 'Chat con cliente',
              icon: const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFFE26112)),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ChatScreen(clienteId: clienteId, nombreCliente: cliente)),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFE26112)))
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Tarjeta superior del cliente y progreso
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF1F242D), Color(0xFF2D3442)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(22),
                            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.12), blurRadius: 14, offset: const Offset(0, 6))],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 24,
                                    backgroundColor: const Color(0xFFE26112),
                                    child: Text(
                                      cliente.isNotEmpty ? cliente[0].toUpperCase() : 'C',
                                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          cliente,
                                          style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          servicio,
                                          style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 13),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Icon(Icons.event_available_rounded, color: Colors.orange.shade300, size: 16),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      '${fecha.isNotEmpty ? "$fecha • " : ""}$hora hrs',
                                      style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.location_on_outlined, color: Colors.orange.shade300, size: 16),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      direccion,
                                      style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 12),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: LinearProgressIndicator(
                                  value: progreso,
                                  minHeight: 7,
                                  backgroundColor: Colors.white.withOpacity(0.15),
                                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFE26112)),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 22),
                        const Padding(
                          padding: EdgeInsets.only(left: 4, bottom: 12),
                          child: Text(
                            'PROCEDIMIENTO OPERATIVO',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: Color(0xFF6B7280)),
                          ),
                        ),

                        // Paso 1: Iniciar ruta
                        _buildStepCard(
                          stepIndex: 0,
                          title: '1. Iniciar Ruta al Domicilio',
                          subtitle: 'Notifica al cliente que ya saliste hacia su ubicación y abre el mapa de navegación.',
                          icon: Icons.directions_car_rounded,
                          activeColor: const Color(0xFFE26112),
                          actionContent: SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => _avanzarEstadoNormal('en_camino', 1),
                              icon: const Icon(Icons.navigation_rounded, color: Colors.white, size: 18),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFE26112),
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 13),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              label: const Text('INICIAR RUTA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ),

                        // Paso 2: Confirmar llegada
                        _buildStepCard(
                          stepIndex: 1,
                          title: '2. Confirmar Llegada',
                          subtitle: 'Al estar en el punto de encuentro, confirma tu llegada para iniciar el tiempo de trabajo.',
                          icon: Icons.location_on_rounded,
                          activeColor: Colors.blue.shade700,
                          actionContent: Column(
                            children: [
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: () => _avanzarEstadoNormal('en_proceso', 2),
                                  icon: const Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 18),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.blue.shade700,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(vertical: 13),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  label: const Text('YA LLEGUÉ AL DOMICILIO', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                ),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => MapaServicioScreen(trabajo: widget.agendaData)),
                                  ),
                                  icon: Icon(Icons.map_outlined, color: Colors.blue.shade700, size: 18),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 11),
                                    side: BorderSide(color: Colors.blue.shade700),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  label: Text('ABRIR MAPA DE RUTA', style: TextStyle(color: Colors.blue.shade700, fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Paso 3: Tomar foto y enviar evidencia
                        _buildStepCard(
                          stepIndex: 2,
                          title: '3. Evidencia y Cierre',
                          subtitle: 'Toma una fotografía clara del trabajo terminado para enviarla al cliente y liberar tu pago.',
                          icon: Icons.camera_alt_rounded,
                          activeColor: Colors.green.shade600,
                          isLast: true,
                          actionContent: SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _capturarYEnviarEvidencia,
                              icon: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 18),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green.shade600,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              label: const Text('TOMAR FOTO Y ENVIAR EVIDENCIA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                if (_currentStep < 3)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -4))],
                    ),
                    child: SafeArea(
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _mostrarModalReporte,
                          icon: Icon(Icons.warning_amber_rounded, color: Colors.amber.shade800),
                          label: Text(
                            'Reportar un inconveniente / Disputa',
                            style: TextStyle(color: Colors.amber.shade900, fontWeight: FontWeight.bold),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: Colors.amber.shade400),
                            backgroundColor: Colors.amber.shade50,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}