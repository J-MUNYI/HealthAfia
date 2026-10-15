import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

// 10.0.2.2 = host machine from the Android emulator. Override with --dart-define=BACKEND_URL=...
const backendUrl = String.fromEnvironment('BACKEND_URL', defaultValue: 'http://10.0.2.2:8080');
final _db = FirebaseFirestore.instance;
String get uid => FirebaseAuth.instance.currentUser!.uid;

Future<String> analyze(int mood, List<String> symptoms, String note) async {
  final r = await http
      .post(Uri.parse('$backendUrl/analyze'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'mood': mood, 'symptoms': symptoms, 'note': note}))
      .timeout(const Duration(seconds: 30));
  return jsonDecode(r.body)['analysis'] as String;
}

Future<void> saveLog(int mood, List<String> symptoms, String note, String analysis) =>
    _db.collection('users').doc(uid).collection('logs').add({
      'mood': mood, 'symptoms': symptoms, 'note': note, 'analysis': analysis,
      'createdAt': FieldValue.serverTimestamp(),
    });

Stream<QuerySnapshot> logs() =>
    _db.collection('users').doc(uid).collection('logs').orderBy('createdAt', descending: true).snapshots();
Stream<QuerySnapshot> therapists() => _db.collection('therapists').snapshots();
Stream<QuerySnapshot> myAppointments() =>
    _db.collection('appointments').where('userId', isEqualTo: uid).snapshots();

/// Books a slot atomically so two people can't take the same time.
Future<void> book(DocumentSnapshot t, String slot) => _db.runTransaction((tx) async {
      final fresh = await tx.get(t.reference);
      final slots = List<String>.from(fresh['slots']);
      if (!slots.remove(slot)) throw 'That slot was just taken';
      tx.update(t.reference, {'slots': slots});
      tx.set(_db.collection('appointments').doc(), {
        'userId': uid, 'therapistId': t.id, 'therapist': fresh['name'],
        'slot': slot, 'createdAt': FieldValue.serverTimestamp(),
      });
    });

/// Adds sample therapists the first time the app runs.
Future<void> seed() async {
  final col = _db.collection('therapists');
  if ((await col.limit(1).get()).docs.isNotEmpty) return;
  const slots = ['Mon 10:00', 'Mon 14:00', 'Tue 09:00', 'Wed 11:00', 'Thu 15:00', 'Fri 10:00'];
  for (final t in [
    ['Dr. Amina Njeri', 'Psychiatrist', 'Trauma, PTSD'],
    ['Dr. Daniel Otieno', 'CBT Therapist', 'Anxiety, anger'],
    ['Dr. Grace Wanjiru', 'Counsellor', 'Sleep, grief'],
  ]) {
    await col.add({'name': t[0], 'role': t[1], 'focus': t[2], 'rating': 4.5, 'slots': slots});
  }
}
