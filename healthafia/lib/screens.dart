import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'main.dart';
import 'services.dart';

const faces = ['😞', '🙁', '😐', '🙂', '😄'];
const symptomList = ['Anxiety', 'Low mood', 'Poor sleep', 'Fatigue', 'Panic', 'Irritability', 'Low appetite', 'Poor focus'];

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthState();
}

class _AuthState extends State<AuthScreen> {
  final email = TextEditingController(), pass = TextEditingController();
  bool signUp = false, busy = false;
  String? err;

  Future<void> go() async {
    setState(() { busy = true; err = null; });
    try {
      final a = FirebaseAuth.instance;
      if (signUp) {
        await a.createUserWithEmailAndPassword(email: email.text.trim(), password: pass.text);
      } else {
        await a.signInWithEmailAndPassword(email: email.text.trim(), password: pass.text);
      }
    } on FirebaseAuthException catch (e) {
      err = e.message;
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                const Icon(Icons.spa, size: 72, color: C.olive),
                Text('HealthAfia', style: Theme.of(c).textTheme.headlineLarge?.copyWith(color: C.brown, fontWeight: FontWeight.w700)),
                const Text('Your calm space to check in with yourself'),
                const SizedBox(height: 24),
                TextField(controller: email, keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.mail_outline), labelText: 'Email')),
                const SizedBox(height: 12),
                TextField(controller: pass, obscureText: true,
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.lock_outline), labelText: 'Password (6+ characters)')),
                if (err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err!, style: const TextStyle(color: C.pink))),
                const SizedBox(height: 20),
                FilledButton(onPressed: busy ? null : go, child: Text(signUp ? 'Create account' : 'Sign in')),
                TextButton(onPressed: () => setState(() => signUp = !signUp),
                    child: Text(signUp ? 'I already have an account' : 'New here? Create an account')),
              ]),
            ),
          ),
        ),
      );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeState();
}

class _HomeState extends State<HomeShell> {
  int i = 0;
  @override
  void initState() { super.initState(); seed(); }

  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(
          title: const Text('HealthAfia', style: TextStyle(fontWeight: FontWeight.w700)),
          actions: [IconButton(tooltip: 'Sign out', icon: const Icon(Icons.logout), onPressed: () => FirebaseAuth.instance.signOut())],
        ),
        body: [const LogScreen(), const HistoryScreen(), const TherapistsScreen(), const AppointmentsScreen()][i],
        bottomNavigationBar: NavigationBar(
          selectedIndex: i,
          indicatorColor: C.olive.withOpacity(.3),
          onDestinationSelected: (v) => setState(() => i = v),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.edit_note), label: 'Check-in'),
            NavigationDestination(icon: Icon(Icons.history), label: 'History'),
            NavigationDestination(icon: Icon(Icons.people_outline), label: 'Therapists'),
            NavigationDestination(icon: Icon(Icons.event_available), label: 'Bookings'),
          ],
        ),
      );
}

class LogScreen extends StatefulWidget {
  const LogScreen({super.key});
  @override
  State<LogScreen> createState() => _LogState();
}

class _LogState extends State<LogScreen> {
  double mood = 3;
  final sel = <String>{};
  final note = TextEditingController();
  String? result;
  bool busy = false;

  Future<void> submit() async {
    setState(() => busy = true);
    String a;
    try {
      a = await analyze(mood.round(), sel.toList(), note.text);
    } catch (_) {
      a = 'Could not reach the analysis service. Your entry was still saved.';
    }
    await saveLog(mood.round(), sel.toList(), note.text, a);
    if (!mounted) return;
    setState(() { busy = false; result = a; sel.clear(); note.clear(); });
  }

  @override
  Widget build(BuildContext c) => ListView(padding: const EdgeInsets.all(20), children: [
        Text('How are you feeling today?', style: Theme.of(c).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
        Center(child: Text(faces[mood.round() - 1], style: const TextStyle(fontSize: 64))),
        Slider(value: mood, min: 1, max: 5, divisions: 4, activeColor: C.olive, label: '${mood.round()}/5',
            onChanged: (v) => setState(() => mood = v)),
        const SizedBox(height: 8),
        const Text('Any symptoms?', style: TextStyle(fontSize: 18)),
        Wrap(spacing: 8, children: [
          for (final s in symptomList)
            FilterChip(label: Text(s, style: const TextStyle(fontSize: 16)), selected: sel.contains(s), selectedColor: C.olive.withOpacity(.4),
                onSelected: (v) => setState(() => v ? sel.add(s) : sel.remove(s))),
        ]),
        const SizedBox(height: 16),
        TextField(controller: note, maxLines: 3, decoration: const InputDecoration(hintText: 'Anything else on your mind? (optional)')),
        const SizedBox(height: 16),
        FilledButton(onPressed: busy ? null : submit, child: Text(busy ? 'Analysing…' : 'Save & get insight')),
        if (result != null)
          Card(margin: const EdgeInsets.only(top: 16), child: Padding(padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [Icon(Icons.auto_awesome, color: C.orange), SizedBox(width: 8), Text('Your insight', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18))]),
                const SizedBox(height: 8), Text(result!, style: const TextStyle(fontSize: 16, height: 1.4)),
              ]))),
      ]);
}

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});
  @override
  Widget build(BuildContext c) => StreamBuilder<QuerySnapshot>(
        stream: logs(),
        builder: (c, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final d = s.data!.docs;
          if (d.isEmpty) return const Center(child: Text('No check-ins yet'));
          return ListView(padding: const EdgeInsets.all(12), children: [
            for (final x in d)
              Card(child: ExpansionTile(
                leading: Text(faces[(x['mood'] as int) - 1], style: const TextStyle(fontSize: 30)),
                title: Text(((x['createdAt'] as Timestamp?)?.toDate().toString().substring(0, 16)) ?? 'Just now'),
                subtitle: Text((x['symptoms'] as List).join(', ')),
                childrenPadding: const EdgeInsets.all(16),
                children: [Text(x['analysis'], style: const TextStyle(fontSize: 16, height: 1.4))],
              )),
          ]);
        },
      );
}

class TherapistsScreen extends StatelessWidget {
  const TherapistsScreen({super.key});
  @override
  Widget build(BuildContext c) => StreamBuilder<QuerySnapshot>(
        stream: therapists(),
        builder: (c, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          return ListView(padding: const EdgeInsets.all(12), children: [
            for (final t in s.data!.docs)
              Card(child: ListTile(
                contentPadding: const EdgeInsets.all(14),
                leading: const CircleAvatar(radius: 28, backgroundColor: C.olive, child: Icon(Icons.person, color: Colors.white)),
                title: Text(t['name'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                subtitle: Text('${t['role']} · ${t['focus']}\n⭐ ${t['rating']} · ${(t['slots'] as List).length} slots open'),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _pick(c, t),
              )),
          ]);
        },
      );

  void _pick(BuildContext c, DocumentSnapshot t) => showModalBottomSheet(
        context: c,
        backgroundColor: C.cream,
        builder: (_) => Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Book ${t['name']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final slot in List<String>.from(t['slots']))
              ActionChip(
                backgroundColor: C.brown, label: Text(slot, style: const TextStyle(color: Colors.white, fontSize: 16)),
                onPressed: () async {
                  final m = ScaffoldMessenger.of(c);
                  Navigator.pop(c);
                  try { await book(t, slot); m.showSnackBar(SnackBar(content: Text('Booked $slot'))); }
                  catch (e) { m.showSnackBar(SnackBar(content: Text('$e'))); }
                },
              ),
          ]),
          const SizedBox(height: 16),
        ])),
      );
}

class AppointmentsScreen extends StatelessWidget {
  const AppointmentsScreen({super.key});
  @override
  Widget build(BuildContext c) => StreamBuilder<QuerySnapshot>(
        stream: myAppointments(),
        builder: (c, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final d = s.data!.docs;
          if (d.isEmpty) return const Center(child: Text("You don't have an appointment yet"));
          return ListView(padding: const EdgeInsets.all(12), children: [
            for (final a in d)
              Card(child: ListTile(
                leading: const Icon(Icons.event, color: C.olive, size: 32),
                title: Text(a['therapist'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                subtitle: Text(a['slot'], style: const TextStyle(fontSize: 16)),
              )),
          ]);
        },
      );
}
