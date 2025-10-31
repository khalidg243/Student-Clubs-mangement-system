import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;

class NotificationService {
  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  final SupabaseClient _supabase = Supabase.instance.client;
  RealtimeChannel? _notificationChannel;

  Future<void> initialize() async {
    // Initialize timezone
    tz.initializeTimeZones();

    // Initialize local notifications
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        // Handle notification tap
        debugPrint('Notification tapped: ${response.payload}');
      },
    );

    // Start listening to new notifications
    _startListeningToNotifications();
  }

  void _startListeningToNotifications() {
    // Subscribe to new notifications
    _notificationChannel = _supabase
        .channel('public:notifications')
        .on(
          RealtimeListenTypes.postgresChanges,
          ChannelFilter(
            event: 'INSERT',
            schema: 'public',
            table: 'notifications',
          ),
          (payload, [ref]) {
            _handleNewNotification(payload);
          },
        );
    
    _notificationChannel?.subscribe();
  }

  Future<void> _handleNewNotification(Map<String, dynamic> payload) async {
    final notification = payload['new'] as Map<String, dynamic>;
    final type = notification['type'] as String?;
    final payloadData = notification['payload'] as Map<String, dynamic>?;
    
    if (type == null || payloadData == null) return;

    String title = 'New Notification';
    String body = '';

    // Handle different notification types
    switch (type) {
      case 'message':
        final senderName = payloadData['sender_name'] as String? ?? 'Someone';
        final messageContent = payloadData['content'] as String? ?? 'sent you a message';
        title = 'New message from $senderName';
        body = messageContent;
        break;
      case 'club_invite':
        final clubName = payloadData['club_name'] as String? ?? 'a club';
        title = 'Club Invitation';
        body = 'You have been invited to join $clubName';
        break;
      case 'event_reminder':
        final eventName = payloadData['event_name'] as String? ?? 'an event';
        title = 'Event Reminder';
        body = 'Reminder: $eventName is coming up soon';
        break;
      default:
        title = 'New Notification';
        body = payloadData.toString();
    }

    // Show local notification
    await _showLocalNotification(
      title: title,
      body: body,
      payload: notification.toString(),
    );

    // Mark notification as read in the database
    try {
      await _supabase
          .from('notifications')
          .update({'read': true})
          .eq('id', notification['id']);
    } catch (e) {
      debugPrint('Error marking notification as read: $e');
    }
  }

  Future<void> _showLocalNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'messages_channel',
      'Messages',
      channelDescription: 'Notifications for new messages',
      importance: Importance.high,
      priority: Priority.high,
    );

    const iosDetails = DarwinNotificationDetails();

    const notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecond,
      title,
      body,
      notificationDetails,
      payload: payload,
    );
  }

  // Method to get unread notifications
  Future<List<Map<String, dynamic>>> getUnreadNotifications() async {
    try {
      final response = await _supabase
          .from('notifications')
          .select()
          .eq('read', false)
          .order('created_at', ascending: false);
      
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('Error fetching unread notifications: $e');
      return [];
    }
  }

  // Method to mark all notifications as read
  Future<void> markAllAsRead() async {
    try {
      await _supabase
          .from('notifications')
          .update({'read': true})
          .eq('read', false);
    } catch (e) {
      debugPrint('Error marking all notifications as read: $e');
    }
  }

  void dispose() {
    _notificationChannel?.unsubscribe();
  }
} 