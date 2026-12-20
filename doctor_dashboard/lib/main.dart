
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:pdfx/pdfx.dart';
import 'firebase_options.dart';

const Color navy = Color(0xFF173B4D);
const Color teal = Color(0xFF168C88);
const Color background = Color(0xFFF4F7F9);
const String backendUrl = 'http://127.0.0.1:8000';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MediConnectDoctorApp());
}

class MediConnectDoctorApp extends StatelessWidget {
  const MediConnectDoctorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MediConnect Doctor Portal',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: background,
        colorScheme: ColorScheme.fromSeed(seedColor: teal),
        fontFamily: 'Arial',
      ),
      home: const AuthGate(),
    );
  }
}

// AUTH GATE

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingScreen();
        }

        if (snapshot.data == null) {
          return const DoctorLoginScreen();
        }

        return DoctorRoleCheck(uid: snapshot.data!.uid);
      },
    );
  }
}

class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator(color: teal)),
    );
  }
}

class DoctorRoleCheck extends StatelessWidget {
  final String uid;

  const DoctorRoleCheck({super.key, required this.uid});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: FirebaseFirestore.instance.collection('users').doc(uid).get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingScreen();
        }

        if (snapshot.hasError) {
          return AccessMessage(
            message: 'Unable to load doctor profile: ${snapshot.error}',
          );
        }

        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const AccessMessage(message: 'Doctor profile not found.');
        }

        final data = snapshot.data!.data()!;

        if (data['role'] != 'doctor') {
          return const AccessMessage(
            message: 'Access denied. This portal is only for doctors.',
          );
        }

        return DoctorDashboard(
          doctorName: (data['name'] ?? 'Doctor').toString(),
        );
      },
    );
  }
}

class AccessMessage extends StatelessWidget {
  final String message;

  const AccessMessage({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 55, color: navy),
              const SizedBox(height: 15),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => FirebaseAuth.instance.signOut(),
                child: const Text('Logout'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// DOCTOR LOGIN

class DoctorLoginScreen extends StatefulWidget {
  const DoctorLoginScreen({super.key});

  @override
  State<DoctorLoginScreen> createState() => _DoctorLoginScreenState();
}

class _DoctorLoginScreenState extends State<DoctorLoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool loading = false;
  bool obscurePassword = true;
  String errorMessage = '';

  Future<void> login() async {
    if (emailController.text.trim().isEmpty ||
        passwordController.text.isEmpty) {
      setState(() => errorMessage = 'Please enter email and password.');
      return;
    }

    setState(() {
      loading = true;
      errorMessage = '';
    });

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passwordController.text,
      );
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        setState(() => errorMessage = e.message ?? 'Login failed.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => errorMessage = 'Something went wrong: $e');
      }
    }

    if (mounted) setState(() => loading = false);
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Container(
            width: 430,
            padding: const EdgeInsets.all(35),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                const Icon(Icons.health_and_safety, color: teal, size: 65),
                const SizedBox(height: 12),
                const Text(
                  'MediConnect',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: navy,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Doctor Portal',
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 35),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email Address',
                    prefixIcon: Icon(Icons.email_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: passwordController,
                  obscureText: obscurePassword,
                  onSubmitted: (_) => login(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() => obscurePassword = !obscurePassword);
                      },
                      icon: Icon(
                        obscurePassword
                            ? Icons.visibility_off
                            : Icons.visibility,
                      ),
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                if (errorMessage.isNotEmpty) ...[
                  const SizedBox(height: 15),
                  Text(
                    errorMessage,
                    style: const TextStyle(color: Colors.red),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 25),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: loading ? null : login,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: navy,
                      foregroundColor: Colors.white,
                    ),
                    child: loading
                        ? const CircularProgressIndicator(
                            color: Colors.white,
                          )
                        : const Text('Login to Dashboard'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// REPORT API

Future<List<Map<String, dynamic>>> fetchDoctorReports() async {
  final user = FirebaseAuth.instance.currentUser;

  if (user == null) {
    throw Exception('Doctor login required.');
  }

  final token = await user.getIdToken();

  final response = await http.get(
    Uri.parse('$backendUrl/doctor/reports'),
    headers: {'Authorization': 'Bearer $token'},
  );

  if (response.statusCode != 200) {
    throw Exception(
      'Unable to load reports (${response.statusCode}): ${response.body}',
    );
  }

  final data = jsonDecode(response.body);

  if (data is List) {
    return List<Map<String, dynamic>>.from(data);
  }

  if (data is Map) {
    return List<Map<String, dynamic>>.from(data['reports'] ?? []);
  }

  throw Exception('Unexpected reports response from server.');
}

// DOCTOR DASHBOARD

class DoctorDashboard extends StatefulWidget {
  final String doctorName;

  const DoctorDashboard({super.key, required this.doctorName});

  @override
  State<DoctorDashboard> createState() => _DoctorDashboardState();
}

class _DoctorDashboardState extends State<DoctorDashboard> {
  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();
  int selectedIndex = 0;

  final sections = [
    'Overview',
    'Patients',
    'Medical Reports',
    'Appointments',
  ];

  final icons = [
    Icons.dashboard_outlined,
    Icons.people_outline,
    Icons.description_outlined,
    Icons.calendar_month_outlined,
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [
      OverviewPage(doctorName: widget.doctorName),
      const PatientsPage(),
      const MedicalReportsPage(),
      const DoctorAppointmentsPage(),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 750;

        return Scaffold(
          key: scaffoldKey,
          drawer: wide
              ? null
              : Drawer(
                  backgroundColor: navy,
                  child: sidebar(isDrawer: true),
                ),
          body: Row(
            children: [
              if (wide)
                Container(
                  width: 245,
                  color: navy,
                  child: sidebar(),
                ),
              Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 75,
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      color: Colors.white,
                      child: Row(
                        children: [
                          if (!wide)
                            IconButton(
                              onPressed: () =>
                                  scaffoldKey.currentState?.openDrawer(),
                              icon: const Icon(Icons.menu),
                            ),
                          Expanded(
                            child: Text(
                              sections[selectedIndex],
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.bold,
                                color: navy,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.account_circle,
                            color: teal,
                            size: 30,
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              widget.doctorName,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          IconButton(
                            tooltip: 'Logout',
                            onPressed: () => FirebaseAuth.instance.signOut(),
                            icon: const Icon(Icons.logout),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: pages[selectedIndex],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget sidebar({bool isDrawer = false}) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(22, 24, 12, 35),
            child: Row(
              children: [
                Icon(
                  Icons.health_and_safety,
                  color: Colors.white,
                  size: 32,
                ),
                SizedBox(width: 12),
                Text(
                  'MediConnect',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(left: 22, bottom: 14),
            child: Text(
              'DOCTOR WORKSPACE',
              style: TextStyle(color: Colors.white60, fontSize: 11),
            ),
          ),
          for (int i = 0; i < sections.length; i++)
            Material(
              color: Colors.transparent,
              child: ListTile(
                selected: selectedIndex == i,
                selectedTileColor: Colors.white.withValues(alpha: 0.18),
                leading: Icon(icons[i], color: Colors.white),
                title: Text(
                  sections[i],
                  style: const TextStyle(color: Colors.white),
                ),
                onTap: () {
                  setState(() => selectedIndex = i);
                  if (isDrawer) {
                    scaffoldKey.currentState?.closeDrawer();
                  }
                },
              ),
            ),
          const Spacer(),
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              'MediConnect Healthcare\nDoctor Portal v1.0',
              style: TextStyle(color: Colors.white60, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}


// OVERVIEW PAGE

class OverviewPage extends StatefulWidget {
  final String doctorName;

  const OverviewPage({super.key, required this.doctorName});

  @override
  State<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends State<OverviewPage> {
  late Future<List<Map<String, dynamic>>> reportsFuture;

  @override
  void initState() {
    super.initState();
    reportsFuture = fetchDoctorReports();
  }

  void refreshReports() {
    setState(() {
      reportsFuture = fetchDoctorReports();
    });
  }

  @override
  Widget build(BuildContext context) {
    final doctor = FirebaseAuth.instance.currentUser;

    if (doctor == null) {
      return const Center(child: Text('Please login again.'));
    }

    final patientsQuery = FirebaseFirestore.instance
        .collection('doctor_patient_access')
        .where('doctorUid', isEqualTo: doctor.uid)
        .where('status', isEqualTo: 'active');

    final appointmentsQuery = FirebaseFirestore.instance
        .collection('appointments')
        .where('doctorUid', isEqualTo: doctor.uid);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Welcome, ${widget.doctorName}',
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                    color: navy,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Refresh dashboard',
                onPressed: refreshReports,
                icon: const Icon(Icons.refresh, color: navy),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Here is your healthcare dashboard overview.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 28),

          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: patientsQuery.snapshots(),
            builder: (context, patientSnapshot) {
              final patientCount = patientSnapshot.hasData
                  ? patientSnapshot.data!.docs.length
                  : 0;

              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: appointmentsQuery.snapshots(),
                builder: (context, appointmentSnapshot) {
                  final appointmentCount = appointmentSnapshot.hasData
                      ? appointmentSnapshot.data!.docs.length
                      : 0;

                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth > 850
                          ? 3
                          : constraints.maxWidth > 500
                              ? 2
                              : 1;

                      return GridView.count(
                        crossAxisCount: columns,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: columns == 1 ? 2.5 : 1.65,
                        children: [
                          StatCard(
                            title: 'My Patients',
                            value: patientSnapshot.hasError
                                ? 'Error'
                                : '$patientCount',
                            icon: Icons.people_alt_outlined,
                            color: teal,
                          ),

                          FutureBuilder<List<Map<String, dynamic>>>(
                            future: reportsFuture,
                            builder: (context, reportSnapshot) {
                              String reportCount;

                              if (reportSnapshot.connectionState ==
                                  ConnectionState.waiting) {
                                reportCount = '...';
                              } else if (reportSnapshot.hasError) {
                                reportCount = 'Error';
                              } else {
                                reportCount =
                                    '${reportSnapshot.data?.length ?? 0}';
                              }

                              return StatCard(
                                title: 'Medical Reports',
                                value: reportCount,
                                icon: Icons.description_outlined,
                                color: Colors.blue,
                              );
                            },
                          ),

                          StatCard(
                            title: 'Appointments',
                            value: appointmentSnapshot.hasError
                                ? 'Error'
                                : '$appointmentCount',
                            icon: Icons.calendar_month_outlined,
                            color: Colors.orange,
                          ),
                        ],
                      );
                    },
                  );
                },
              );
            },
          ),

          const SizedBox(height: 28),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quick Information',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: navy,
                  ),
                ),
                SizedBox(height: 14),
                InfoRow(
                  icon: Icons.verified_user_outlined,
                  text: 'Your doctor account is active.',
                ),
                InfoRow(
                  icon: Icons.security_outlined,
                  text: 'Patient access is controlled by patient consent.',
                ),
                InfoRow(
                  icon: Icons.people_outline,
                  text: 'View patients who have shared their profiles.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: color, size: 30),
          Text(
            value,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: navy,
            ),
          ),
          Text(
            title,
            style: const TextStyle(
              color: Colors.black54,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const InfoRow({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, color: teal, size: 21),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

// PATIENTS PAGE

class PatientsPage extends StatelessWidget {
  const PatientsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final doctor = FirebaseAuth.instance.currentUser;

    if (doctor == null) {
      return const Center(child: Text('Please login again.'));
    }

    final query = FirebaseFirestore.instance
        .collection('doctor_patient_access')
        .where('doctorUid', isEqualTo: doctor.uid)
        .where('status', isEqualTo: 'active');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'My Patients',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: navy,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Patients who have granted you profile access.',
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 20),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: query.snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: teal),
                );
              }

              if (snapshot.hasError) {
                return Center(
                  child: Text('Unable to load patients: ${snapshot.error}'),
                );
              }

              final documents = snapshot.data?.docs ?? [];

              if (documents.isEmpty) {
                return const Center(
                  child: Text('No patients have shared access yet.'),
                );
              }

              return ListView.builder(
                itemCount: documents.length,
                itemBuilder: (context, index) {
                  final patientUid =
                      documents[index].data()['patientUid'] as String?;

                  if (patientUid == null) {
                    return const SizedBox.shrink();
                  }

                  return PatientCard(patientUid: patientUid);
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class PatientCard extends StatelessWidget {
  final String patientUid;

  const PatientCard({super.key, required this.patientUid});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: FirebaseFirestore.instance.collection('users').doc(patientUid).get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Card(
            child: ListTile(
              leading: CircularProgressIndicator(),
              title: Text('Loading patient...'),
            ),
          );
        }

        if (snapshot.hasError || !snapshot.hasData || !snapshot.data!.exists) {
          return const Card(
            child: ListTile(
              leading: Icon(Icons.person_off_outlined),
              title: Text('Patient profile unavailable'),
            ),
          );
        }

        final data = snapshot.data!.data()!;
        final name = (data['name'] ?? 'Patient').toString();
        final email = (data['email'] ?? 'No email available').toString();

        return Card(
          color: Colors.white,
          elevation: 1,
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 8,
            ),
            leading: const CircleAvatar(
              backgroundColor: Color(0xFFE0F2F1),
              child: Icon(Icons.person, color: teal),
            ),
            title: Text(
              name,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),
            subtitle: Text(email),
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 17,
              color: teal,
            ),
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Patient Profile'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const CircleAvatar(
                        radius: 30,
                        backgroundColor: background,
                        child: Icon(Icons.person, size: 35, color: teal),
                      ),
                      const SizedBox(height: 20),
                      Text('Name: $name'),
                      const SizedBox(height: 10),
                      Text('Email: $email'),
                      const SizedBox(height: 10),
                      Text(
                        'Patient ID: $patientUid',
                        style: const TextStyle(fontSize: 11),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Access: Active',
                        style: TextStyle(color: teal),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

// MEDICAL REPORTS PAGE

class MedicalReportsPage extends StatefulWidget {
  const MedicalReportsPage({super.key});

  @override
  State<MedicalReportsPage> createState() => _MedicalReportsPageState();
}

class _MedicalReportsPageState extends State<MedicalReportsPage> {
  late Future<List<Map<String, dynamic>>> reportsFuture;

  @override
  void initState() {
    super.initState();
    reportsFuture = fetchDoctorReports();
  }

  void refreshReports() {
    setState(() {
      reportsFuture = fetchDoctorReports();
    });
  }

  Future<void> openReport(Map<String, dynamic> report) async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please login again.');
      }

      final token = await user.getIdToken();
      final reportId = report['reportId']?.toString();

      if (reportId == null || reportId.isEmpty) {
        throw Exception('Report ID is missing.');
      }

      final response = await http.get(
        Uri.parse('$backendUrl/reports/$reportId/file'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode != 200) {
        throw Exception(
          'PDF download failed (${response.statusCode}): ${response.body}',
        );
      }

      final bytes = response.bodyBytes;

      if (bytes.isEmpty) {
        throw Exception('Downloaded PDF is empty.');
      }

      if (bytes.length < 5 ||
          String.fromCharCodes(bytes.take(5)) != '%PDF-') {
        throw Exception(
          'Server did not return a valid PDF file. Check backend response.',
        );
      }

      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReportPdfViewerPage(
            bytes: bytes,
            fileName: report['fileName']?.toString() ?? 'Medical Report',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Medical Reports',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: navy,
                  ),
                ),
              ),
              IconButton(
                onPressed: refreshReports,
                icon: const Icon(Icons.refresh),
                tooltip: 'Refresh reports',
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Medical reports shared by your connected patients.',
          ),
          const SizedBox(height: 20),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: reportsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: teal),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Error loading reports:\n${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  );
                }

                final reports = snapshot.data ?? [];

                if (reports.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.folder_open_outlined,
                          size: 65,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'No shared medical reports yet.',
                          style: TextStyle(fontSize: 17),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: reports.length,
                  itemBuilder: (context, index) {
                    final report = reports[index];
                    final patientUid =
                        report['patientUid']?.toString() ?? '';

                    return Card(
                      color: Colors.white,
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFE0F2F1),
                          child: Icon(
                            Icons.picture_as_pdf,
                            color: teal,
                          ),
                        ),
                        title: Text(
                          report['fileName']?.toString() ?? 'Medical Report',
                        ),
                        subtitle: FutureBuilder<
                            DocumentSnapshot<Map<String, dynamic>>>(
                          future: FirebaseFirestore.instance
                              .collection('users')
                              .doc(patientUid)
                              .get(),
                          builder: (context, userSnapshot) {
                            String patientName = patientUid;

                            if (userSnapshot.hasData &&
                                userSnapshot.data!.exists) {
                              final userData =
                                  userSnapshot.data!.data()!;
                              patientName =
                                  userData['name']?.toString() ??
                                  userData['displayName']?.toString() ??
                                  patientUid;
                            }

                            return Text('Patient: $patientName');
                          },
                        ),
                        trailing: ElevatedButton.icon(
                          onPressed: () => openReport(report),
                          icon: const Icon(Icons.visibility),
                          label: const Text('View PDF'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: navy,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// PDF VIEWER

class ReportPdfViewerPage extends StatefulWidget {
  final Uint8List bytes;
  final String fileName;

  const ReportPdfViewerPage({
    super.key,
    required this.bytes,
    required this.fileName,
  });

  @override
  State<ReportPdfViewerPage> createState() => _ReportPdfViewerPageState();
}

class _ReportPdfViewerPageState extends State<ReportPdfViewerPage> {
  PdfControllerPinch? pdfController;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _initializePdf();
  }

  Future<void> _initializePdf() async {
    try {
      final document = await PdfDocument.openData(widget.bytes);

      if (!mounted) {
        await document.close();
        return;
      }

      setState(() {
        pdfController = PdfControllerPinch(document: Future.value(document));
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          errorMessage = 'Unable to display PDF: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    pdfController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.fileName,
          style: const TextStyle(color: navy),
        ),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: navy),
      ),
      body: errorMessage != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  errorMessage!,
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : pdfController == null
              ? const Center(
                  child: CircularProgressIndicator(color: teal),
                )
              : PdfViewPinch(controller: pdfController!),
    );
  }
}

// APPOINTMENTS PAGE

class DoctorAppointmentsPage extends StatelessWidget {
  const DoctorAppointmentsPage({super.key});

  Future<void> updateStatus(
    BuildContext context,
    String appointmentId,
    String status,
  ) async {
    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(appointmentId)
          .update({'status': status});

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Appointment ${status.toUpperCase()} successfully.',
            ),
            backgroundColor: teal,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Update failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final doctor = FirebaseAuth.instance.currentUser;

    if (doctor == null) {
      return const Center(child: Text('Please login again.'));
    }

    final query = FirebaseFirestore.instance
        .collection('appointments')
        .where('doctorUid', isEqualTo: doctor.uid);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Appointments',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: navy,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'View and manage patient appointment requests.',
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 20),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: query.snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: teal),
                );
              }

              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    'Unable to load appointments: ${snapshot.error}',
                  ),
                );
              }

              final docs = snapshot.data?.docs ?? [];

              if (docs.isEmpty) {
                return const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_month_outlined,
                        size: 60,
                        color: Colors.grey,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'No appointments yet',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: navy,
                        ),
                      ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  final doc = docs[index];
                  final data = doc.data();
                  final patientUid =
                      (data['patientUid'] ?? '').toString();
                  final dateValue = data['appointmentDate'];
                  final date = dateValue is Timestamp
                      ? dateValue.toDate()
                      : DateTime.now();
                  final status =
                      (data['status'] ?? 'pending').toString();

                  return AppointmentCard(
                    patientUid: patientUid,
                    date: date,
                    status: status,
                    onAccept: () =>
                        updateStatus(context, doc.id, 'accepted'),
                    onReject: () =>
                        updateStatus(context, doc.id, 'rejected'),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

// APPOINTMENT CARD

class AppointmentCard extends StatelessWidget {
  final String patientUid;
  final DateTime date;
  final String status;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  const AppointmentCard({
    super.key,
    required this.patientUid,
    required this.date,
    required this.status,
    required this.onAccept,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final isAccepted = status == 'accepted';
    final isRejected = status == 'rejected';

    final statusColor = isAccepted
        ? Colors.green
        : isRejected
            ? Colors.red
            : Colors.orange;

    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: FirebaseFirestore.instance
          .collection('users')
          .doc(patientUid)
          .get(),
      builder: (context, snapshot) {
        String patientName = 'Loading patient...';
        String patientEmail = '';

        if (snapshot.hasData && snapshot.data!.exists) {
          final patientData = snapshot.data!.data()!;
          patientName = (patientData['name'] ?? 'Patient').toString();
          patientEmail = (patientData['email'] ?? '').toString();
        } else if (snapshot.hasError) {
          patientName = 'Patient profile unavailable';
        }

        return Card(
          color: Colors.white,
          elevation: 2,
          margin: const EdgeInsets.only(bottom: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 25,
                      backgroundColor: teal.withValues(alpha: 0.12),
                      child: const Icon(
                        Icons.person,
                        color: teal,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            patientName,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: navy,
                            ),
                          ),
                          if (patientEmail.isNotEmpty)
                            Text(
                              patientEmail,
                              style: const TextStyle(
                                color: Colors.black54,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        status.toUpperCase(),
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 30),
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_month,
                      color: teal,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${date.day}/${date.month}/${date.year}',
                      style: const TextStyle(
                        color: navy,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                if (status == 'pending') ...[
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: onAccept,
                          icon: const Icon(Icons.check),
                          label: const Text('Accept'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: teal,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onReject,
                          icon: const Icon(Icons.close),
                          label: const Text('Reject'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
