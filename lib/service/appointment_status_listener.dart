import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:genome/service/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';

class CustomerServiceNotificationListener {
  static final CustomerServiceNotificationListener _instance = CustomerServiceNotificationListener._internal();
  static CustomerServiceNotificationListener get instance => _instance;

  StreamSubscription<QuerySnapshot>? _customerServiceSub;
  final Map<String, StreamSubscription<QuerySnapshot>> _messageSubscriptions = {};

  CustomerServiceNotificationListener._internal();

  Future<void> startForPatient(String patientUid) async {
    // لو شغال بالفعل متعملش اشتراك تاني
    if (_customerServiceSub != null) {
      print('⚠️ Customer service listener already running');
      return;
    }

    print('🚀 Starting customer service notification listener for patient: $patientUid');
    final prefs = await SharedPreferences.getInstance();

    // Configure Firestore for background execution
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );

    // Listen to customer's chats for new messages from doctors
    _customerServiceSub = FirebaseFirestore.instance
        .collection('chats')
        .where('patientId', isEqualTo: patientUid)
        .snapshots(includeMetadataChanges: true) // Include metadata changes for better background handling
        .listen((snapshot) async {
          print('📡 Customer service listener: Received snapshot with ${snapshot.docs.length} chats');

          if (snapshot.docs.isEmpty) {
            print('⚠️ No chats found for this patient. Make sure you have started conversations with doctors.');
          }

          for (final chatDoc in snapshot.docs) {
            final chatId = chatDoc.id;
            final chatData = chatDoc.data();
            final doctorName = chatData['doctorName'] as String? ?? 'Doctor';

            print('🔍 Found chat: $chatId with doctor: $doctorName, patientId: ${chatData['patientId']}');

            // Start listening to messages in this chat if not already listening
            if (!_messageSubscriptions.containsKey(chatId)) {
              print('🎧 Starting message listener for chat: $chatId with doctor: $doctorName');

              _messageSubscriptions[chatId] = FirebaseFirestore.instance
                  .collection('chats')
                  .doc(chatId)
                  .collection('messages')
                  .orderBy('timestamp', descending: true)
                  .limit(1) // Only listen to the latest message
                  .snapshots(includeMetadataChanges: true) // Include metadata for better background sync
                  .listen((messageSnapshot) async {
                    print('📨 Message snapshot received for chat $chatId: ${messageSnapshot.docs.length} messages');

                    if (messageSnapshot.docs.isNotEmpty) {
                      final latestMessage = messageSnapshot.docs.first.data();
                      final messageText = latestMessage['text'] as String?;
                      final senderId = latestMessage['senderId'] as String?;
                      final receiverId = latestMessage['receiverId'] as String?;
                      final timestamp = latestMessage['timestamp'];

                      print('💬 RAW MESSAGE DATA:');
                      print('   - Text: "$messageText"');
                      print('   - Sender: "$senderId"');
                      print('   - Receiver: "$receiverId"');
                      print('   - Timestamp: $timestamp');
                      print('   - Patient UID: "$patientUid"');

                      // Check if this message is for this patient
                      if (receiverId == patientUid && messageText != null && senderId != null) {
                        print('✅ Message is for this patient');

                        // Check if this is a new message from doctor (not from patient)
                        if (senderId != patientUid) { // Message from doctor
                          print('👨‍⚕️ Message is from doctor (sender: $senderId, patient: $patientUid)');

                          // Create a unique key for this message based on timestamp
                          final messageKey = 'cs_msg_${chatId}_${timestamp?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch}';
                          final alreadyNotified = prefs.getBool(messageKey) ?? false;

                          print('🔑 Message key: $messageKey, already notified: $alreadyNotified');

                          if (!alreadyNotified) {
                            print('🔔 NEW DOCTOR MESSAGE: "$messageText" from $doctorName');

                            await LocalNotificationService.instance.show(
                              title: 'New Message from $doctorName',
                              body: messageText.length > 50
                                  ? '${messageText.substring(0, 50)}...'
                                  : messageText,
                            );

                            // Mark as notified
                            await prefs.setBool(messageKey, true);

                            // Clean up old message notifications
                            await _cleanupOldMessageNotifications(chatId, prefs);

                            print('✅ Customer service notification sent successfully');
                          } else {
                            print('⏭️ Message already notified, skipping');
                          }
                        } else {
                          print('📤 Message is from patient (not doctor), ignoring');
                        }
                      } else {
                        print('❌ Message is not for this patient or missing data');
                      }
                    } else {
                      print('📭 No messages in snapshot for chat $chatId');
                    }
                  });
            }
          }

          // Clean up listeners for chats that no longer exist
          final currentChatIds = snapshot.docs.map((doc) => doc.id).toSet();
          final subscriptionKeys = _messageSubscriptions.keys.toList();

          for (final chatId in subscriptionKeys) {
            if (!currentChatIds.contains(chatId)) {
              print('🗑️ Cleaning up message listener for removed chat: $chatId');
              await _messageSubscriptions[chatId]?.cancel();
              _messageSubscriptions.remove(chatId);
            }
          }
        },
        onError: (error) {
          print('❌ Error in customer service notification listener: $error');
        });
  }

  Future<void> _cleanupOldMessageNotifications(String chatId, SharedPreferences prefs) async {
    final allKeys = prefs.getKeys().where((key) => key.startsWith('cs_msg_$chatId')).toList();
    if (allKeys.length > 20) {
      // Sort by key and remove oldest (keep most recent 20)
      allKeys.sort();
      final keysToRemove = allKeys.take(allKeys.length - 20).toList();
      for (final key in keysToRemove) {
        await prefs.remove(key);
      }
      print('🧹 Cleaned up ${keysToRemove.length} old customer service message notifications');
    }
  }

  Future<void> stop() async {
    print('🛑 Stopping customer service notification listener');
    await _customerServiceSub?.cancel();
    _customerServiceSub = null;

    // Cancel all message subscriptions
    for (final subscription in _messageSubscriptions.values) {
      await subscription.cancel();
    }
    _messageSubscriptions.clear();

    print('🧹 Cleaned up all customer service subscriptions');
  }

  // Test method to manually trigger a notification
  Future<void> testNotification() async {
    print('🧪 Testing customer service notification manually');

    await LocalNotificationService.instance.show(
      title: '🔔 TEST: Doctor Message',
      body: 'This is a TEST notification - you should see this on your device!',
    );

    print('✅ Test notification sent - check your device!');
  }

  // Test background notification (simulate what happens when app is backgrounded)
  Future<void> testBackgroundNotification() async {
    print('🧪 Testing background notification simulation');

    // Simulate receiving a message after a delay (like when app is backgrounded)
    await Future.delayed(const Duration(seconds: 3));

    await LocalNotificationService.instance.show(
      title: '🎯 BACKGROUND TEST',
      body: 'This notification was triggered after app went to background!',
    );

    print('✅ Background test notification sent');
  }
}



class AppointmentStatusListener {
  AppointmentStatusListener._();
  static final AppointmentStatusListener instance =
      AppointmentStatusListener._();

  StreamSubscription<QuerySnapshot>? _sub;

  Future<void> startForPatient(String patientUid) async {
    // لو شغال بالفعل متعملش اشتراك تاني
    if (_sub != null) return;

    print('🚀 Starting appointment status listener for patient: $patientUid');
    final prefs = await SharedPreferences.getInstance();

    _sub = FirebaseFirestore.instance
        .collection('appointments')
        .where('patientId', isEqualTo: patientUid)
        .snapshots()
        .listen((snapshot) async {
          print('📡 Received appointment snapshot with ${snapshot.docs.length} documents');

          for (final doc in snapshot.docs) {
            final data = doc.data();

            final status = (data['status'] ?? '').toString();
            final patientName = (data['patientName'] ?? '').toString();
            final date = (data['date'] ?? '').toString();
            final time = (data['time'] ?? '').toString();

            // نخزن آخر status لكل appointment عشان نعرف التغيير
            final key = 'appt_status_${doc.id}';
            final oldStatus = prefs.getString(key);

            // أول مرة نشوفه → نخزنه بس من غير Notification (عشان ما يفرقعش إشعارات أول ما يفتح)
            if (oldStatus == null) {
              print('📝 First time seeing appointment ${doc.id} with status: $status');
              await prefs.setString(key, status);
              continue;
            }

            // لو اتغير → Notification
            if (oldStatus != status && status.isNotEmpty) {
              print('🔄 Status changed for appointment ${doc.id}: "$oldStatus" -> "$status"');
              await prefs.setString(key, status);

              final body = _buildBody(
                status: status,
                patientName: patientName,
                date: date,
                time: time,
              );

              print('📱 Showing notification: "$body"');
              try {
                await LocalNotificationService.instance.show(
                  title: 'Appointment Update',
                  body: body,
                );
                print('✅ Notification sent successfully for appointment ${doc.id}');
              } catch (e) {
                print('❌ Error sending notification: $e');
              }
            }
          }

          // تنظيف المفاتيح القديمة للـ appointments المحذوفة
          await _cleanupOldAppointmentKeys(snapshot.docs.map((doc) => doc.id).toSet(), prefs);
        },
        onError: (error) {
          print('❌ Error in appointment status listener: $error');
        });
  }


  Future<void> stop() async {
    print('🛑 Stopping appointment status listener');
    await _sub?.cancel();
    _sub = null;

    // تنظيف SharedPreferences عند الإيقاف
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where((key) => key.startsWith('appt_status_')).toList();
    for (final key in keys) {
      await prefs.remove(key);
    }
    print('🧹 Cleaned up ${keys.length} appointment status keys');
  }

  Future<void> _cleanupOldAppointmentKeys(Set<String> currentAppointmentIds, SharedPreferences prefs) async {
    final allKeys = prefs.getKeys().where((key) => key.startsWith('appt_status_')).toList();
    final appointmentIdsInPrefs = allKeys.map((key) => key.replaceFirst('appt_status_', '')).toSet();

    // العثور على المفاتيح القديمة (appointments تم حذفها)
    final oldAppointmentIds = appointmentIdsInPrefs.difference(currentAppointmentIds);

    if (oldAppointmentIds.isNotEmpty) {
      print('🗑️ Cleaning up ${oldAppointmentIds.length} old appointment keys');
      for (final appointmentId in oldAppointmentIds) {
        await prefs.remove('appt_status_$appointmentId');
      }
    }
  }

  String _buildBody({
    required String status,
    required String patientName,
    required String date,
    required String time,
  }) {
    switch (status) {
      case 'Approved':
        return 'Your appointment was approved.\n$date $time';
      case 'Done':
        return 'Your appointment is completed.\n$date $time';
      case 'Cancel':
        return 'Your appointment was canceled.\n$date $time';
      default:
        return 'Status updated to $status.\n$date $time';
    }
  }
}
