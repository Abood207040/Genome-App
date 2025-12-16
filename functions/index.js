const functions = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();

exports.onAppointmentStatusChange = functions.firestore
  .document("appointments/{id}")
  .onUpdate(async (change) => {

    const before = change.before.data();
    const after = change.after.data();

    if (before.status === after.status) return null;

    // Get FCM token from user document
    const userDoc = await admin.firestore()
      .collection('users')
      .doc(after.patientId)
      .get();

    if (!userDoc.exists) {
      console.log('User document not found for patientId:', after.patientId);
      return null;
    }

    const token = userDoc.data().fcmToken;
    if (!token) {
      console.log('No FCM token found for user:', after.patientId);
      return null;
    }

    let body = "";

    switch (after.status) {
      case "Approved":
        body = "Your appointment has been approved.";
        break;
      case "Done":
        body = "Your appointment is completed.";
        break;
      case "Cancel":
        body = "Your appointment was canceled.";
        break;
      default:
        body = `Appointment status updated to ${after.status}`;
    }

    await admin.messaging().sendToDevice(token, {
      notification: {
        title: "Appointment Update",
        body: body,
      },
    });

    return null;
  });
