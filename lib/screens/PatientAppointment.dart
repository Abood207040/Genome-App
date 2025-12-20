import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:genome/src/theme_provider.dart';
import 'package:genome/src/utils/language_provider.dart';
import '../main.dart';

class MyAppointmentsPage extends StatelessWidget {
  const MyAppointmentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.isDarkMode;
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return Scaffold(
        body: Center(
          child: AutoTranslateText(
            "You must be logged in",
            style: TextStyle(
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xffeef0f8),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: isDark ? Colors.redAccent : const Color(0xffB71C1C),
            size: 30
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: AutoTranslateText(
          "My Appointments",
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white : const Color(0xff1F3C88),
          ),
        ),
        centerTitle: true,
      ),

      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: StreamBuilder(
          stream: FirebaseFirestore.instance
              .collection('appointments')
              .where('patientId', isEqualTo: user.uid)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(child: AutoTranslateText("Error: ${snapshot.error}"));
            }

            final docs = snapshot.data?.docs ?? [];

            if (docs.isEmpty) {
              return Center(
                child: AutoTranslateText(
                  "No Appointments Found",
                  style: TextStyle(
                    fontSize: 18,
                    color: isDark ? Colors.grey[400] : Colors.grey,
                  ),
                ),
              );
            }

            return ListView.builder(
              itemCount: docs.length,
              itemBuilder: (context, index) {
                final ap = docs[index];
                final data = ap.data() as Map<String, dynamic>;

                return _appointmentCard(
                  appointment: data,
                  isDark: isDark,
                );
              },
            );
          },
        ),
      ),
    );
  }

  // ------------------ Appointment Card UI ------------------

  Widget _appointmentCard({
    required Map<String, dynamic> appointment,
    required bool isDark,
  }) {
    final doctorName = appointment['doctorName'];
    final status = appointment['status'];
    final date = appointment['date'];
    final time = appointment['time'];

    Color statusColor = Colors.orange;
    if (status == "Approved") statusColor = Colors.green;
    if (status == "Rejected") statusColor = Colors.red;
    if (status == "Done") statusColor = Colors.blue;
    if (status == "Cancel") statusColor = Colors.orange;

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 6,
            offset: const Offset(0, 3),
          )
        ],
      ),

      child: Row(
        children: [
          Container(
            width: 55,
            height: 55,
            decoration: BoxDecoration(
              color: const Color(0xff1F3C88),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(Icons.calendar_month,
                color: Colors.white, size: 30),
          ),

          const SizedBox(width: 18),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AutoTranslateText(
                  "Dr. $doctorName",
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : const Color(0xff1F3C88),
                  ),
                ),
                const SizedBox(height: 5),
                AutoTranslateText("Date: $date"),
                AutoTranslateText("Time: $time"),
                const SizedBox(height: 7),
                AutoTranslateText(
                  status,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                )
              ],
            ),
          ),
        ],
      ),
    );
  }
}
