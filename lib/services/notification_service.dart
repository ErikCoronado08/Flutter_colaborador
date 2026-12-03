import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static const String keyNotifiedIds = 'notified_solicitud_ids';
  static const String keyAcceptedIds = 'accepted_solicitud_ids';

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

  Future<void> init(GlobalKey<NavigatorState> navigatorKey) async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    await flutterLocalNotificationsPlugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        if (response.payload == 'nueva_solicitud') {
          navigatorKey.currentState?.pushNamed('/solicitudes');
        }
      },
    );

    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  /// Verifica si esta solicitud ya fue notificada o aceptada anteriormente
  Future<bool> yaFueProcesada(String solicitudId) async {
    if (solicitudId.isEmpty) return false;
    final prefs = await SharedPreferences.getInstance();
    final notified = prefs.getStringList(keyNotifiedIds) ?? [];
    final accepted = prefs.getStringList(keyAcceptedIds) ?? [];
    return notified.contains(solicitudId) || accepted.contains(solicitudId);
  }

  /// Marca la solicitud como notificada/aceptada para que no se repita
  Future<void> registrarComoProcesada(String solicitudId, {bool aceptada = false}) async {
    if (solicitudId.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();

    final notified = prefs.getStringList(keyNotifiedIds) ?? [];
    if (!notified.contains(solicitudId)) {
      notified.add(solicitudId);
      await prefs.setStringList(keyNotifiedIds, notified);
    }

    if (aceptada) {
      final accepted = prefs.getStringList(keyAcceptedIds) ?? [];
      if (!accepted.contains(solicitudId)) {
        accepted.add(solicitudId);
        await prefs.setStringList(keyAcceptedIds, accepted);
      }
    }
  }

  Future<void> mostrarNotificacion({
    required int id,
    required String title,
    required String body,
    required String payload,
    String? solicitudId,
  }) async {
    final String claveUnica = (solicitudId ?? id.toString()).trim();

    if (payload == 'nueva_solicitud' && await yaFueProcesada(claveUnica)) {
      return;
    }

    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'jobhub_solicitudes',
      'Nuevas Solicitudes',
      channelDescription: 'Notificaciones de nuevos clientes que quieren contratarte',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
      enableVibration: true,
    );

    const NotificationDetails platformChannelSpecifics =
        NotificationDetails(android: androidPlatformChannelSpecifics);

    await flutterLocalNotificationsPlugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: platformChannelSpecifics,
      payload: payload,
    );

    if (payload == 'nueva_solicitud') {
      await registrarComoProcesada(claveUnica);
    }
  }
}