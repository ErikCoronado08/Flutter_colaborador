import 'package:flutter/material.dart';
import '../usuario/agenda_screen.dart';
import 'chat_screen.dart';

class AceptadoScreen extends StatelessWidget {
  final Map<String, dynamic> trabajo;
  final double miRating;

  const AceptadoScreen({
    super.key,
    required this.trabajo,
    required this.miRating,
  });

  @override
  Widget build(BuildContext context) {
    final String clienteId = (trabajo['cliente_id'] ?? '').toString();
    final String nombreCliente = (trabajo['cliente'] ?? trabajo['nombre'] ?? 'Cliente').toString();
    final String categoriaTitulo = (trabajo['servicio'] ?? trabajo['titulo'] ?? trabajo['categoria'] ?? 'Servicio Agendado').toString();
    final String direccionServicio = (trabajo['direccion'] ?? 'Dirección registrada por el cliente').toString();
    final String fechaProgramada = (trabajo['fecha'] ?? '').toString();
    final String horaProgramada = (trabajo['hora'] ?? '').toString();

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: Colors.green.shade50, shape: BoxShape.circle),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.green.shade100, shape: BoxShape.circle),
                  child: Icon(Icons.check_rounded, color: Colors.green.shade600, size: 60),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                '¡SERVICIO AGENDADO!',
                style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900, letterSpacing: 1.0, color: Color(0xFF111111)),
              ),
              const SizedBox(height: 10),
              Text(
                'Has confirmado la cita con $nombreCliente. Puedes escribirle por el chat y consultar el servicio en tu calendario.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Colors.grey.shade600, height: 1.5),
              ),
              const SizedBox(height: 24),

              // 1. Botón de Chat con el cliente
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    side: const BorderSide(color: Color(0xFFE26112), width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ChatScreen(
                          clienteId: clienteId,
                          nombreCliente: nombreCliente,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFFE26112)),
                  label: const Text(
                    'ENVIAR MENSAJE AL CLIENTE',
                    style: TextStyle(color: Color(0xFFE26112), fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Tarjeta resumen de la cita programada
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE26112).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.work_outline_rounded, color: Color(0xFFE26112), size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                categoriaTitulo,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF111111)),
                              ),
                              if (fechaProgramada.isNotEmpty || horaProgramada.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Cita: $fechaProgramada ${horaProgramada.isNotEmpty ? "• $horaProgramada hrs" : ""}',
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFFE26112)),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(height: 1),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.location_on_outlined, size: 18, color: Colors.grey),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            direccionServicio,
                            style: const TextStyle(fontSize: 13, color: Colors.black87, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // 2. Ir al calendario / agenda para ver servicios programados
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE26112),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const AgendaScreen()),
                    );
                  },
                  icon: const Icon(Icons.calendar_month_rounded, color: Colors.white, size: 20),
                  label: const Text(
                    'VER EN MI CALENDARIO',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Volver a solicitudes',
                  style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}