
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:pdfx/pdfx.dart';

import 'firebase_options.dart';

const teal = Color(0xFF087E8B);
const bg = Color(0xFFF4FAFB);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  await Hive.initFlutter();
  await Hive.openBox('saved_reports');

  runApp(const MediConnectApp());
}

// --------------------------------------------------
// MAIN APP
// --------------------------------------------------

class MediConnectApp extends StatelessWidget {
  const MediConnectApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MediConnect',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: teal,
        scaffoldBackgroundColor: bg,
        colorScheme: ColorScheme.fromSeed(seedColor: teal),
        appBarTheme: const AppBarTheme(
          backgroundColor: teal,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: teal,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(
              horizontal: 22,
              vertical: 14,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
      home: const WelcomeScreen(),
    );
  }
}

// --------------------------------------------------
// WELCOME SCREEN
// --------------------------------------------------

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.health_and_safety,
                  color: teal,
                  size: 100,
                ),
                const SizedBox(height: 25),
                const Text(
                  'MediConnect',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.bold,
                    color: teal,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'AI-Powered Smart Healthcare Assistant',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 17),
                ),
                const SizedBox(height: 15),
                const Text(
                  'Understand your medical reports, connect with doctors, '
                  'and manage your healthcare journey in one place.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54, height: 1.5),
                ),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AuthScreen(),
                        ),
                      );
                    },
                    child: const Text('Get Started'),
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

// --------------------------------------------------
// AUTH SCREEN
// --------------------------------------------------

class AuthScreen extends StatelessWidget {
  const AuthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Welcome to MediConnect')),
      body: Padding(
        padding: const EdgeInsets.all(25),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.person_outline, size: 75, color: teal),
                const SizedBox(height: 20),
                const Text(
                  'Your Health, Connected',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 35),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const LoginScreen(),
                        ),
                      );
                    },
                    child: const Text('Login'),
                  ),
                ),
                const SizedBox(height: 15),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SignupScreen(),
                        ),
                      );
                    },
                    child: const Text('Create Account'),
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

// --------------------------------------------------
// LOGIN SCREEN
// --------------------------------------------------

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool isLoading = false;
  bool hidePassword = true;

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> login() async {
    if (emailController.text.trim().isEmpty ||
        passwordController.text.isEmpty) {
      showMessage('Please enter email and password.');
      return;
    }

    setState(() => isLoading = true);

    try {
      final credential =
          await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passwordController.text,
      );

      final user = credential.user!;

      final profile = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      final name =
          profile.data()?['name'] ?? user.displayName ?? 'Patient';

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => DashboardScreen(patientName: name),
        ),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? 'Login failed.');
    } catch (e) {
      showMessage('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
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
      appBar: AppBar(title: const Text('Login')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(25),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                const Icon(Icons.lock_outline, size: 65, color: teal),
                const SizedBox(height: 25),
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
                  obscureText: hidePassword,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        hidePassword
                            ? Icons.visibility
                            : Icons.visibility_off,
                      ),
                      onPressed: () {
                        setState(() => hidePassword = !hidePassword);
                      },
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 25),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : login,
                    child: Text(isLoading ? 'Please wait...' : 'Login'),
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

// --------------------------------------------------
// SIGNUP SCREEN
// --------------------------------------------------

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool isLoading = false;
  bool hidePassword = true;

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> signup() async {
    final name = nameController.text.trim();
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (name.isEmpty || email.isEmpty || password.isEmpty) {
      showMessage('Please fill in all fields.');
      return;
    }

    if (password.length < 6) {
      showMessage('Password must contain at least 6 characters.');
      return;
    }

    setState(() => isLoading = true);

    try {
      final credential =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = credential.user!;

      await user.updateDisplayName(name);

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({
        'name': name,
        'email': email,
        'role': 'patient',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => DashboardScreen(patientName: name),
        ),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? 'Account creation failed.');
    } catch (e) {
      showMessage('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(25),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                const Icon(Icons.person_add_alt_1, size: 65, color: teal),
                const SizedBox(height: 25),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: Icon(Icons.person_outline),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email Address',
                    prefixIcon: Icon(Icons.email_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: passwordController,
                  obscureText: hidePassword,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        hidePassword
                            ? Icons.visibility
                            : Icons.visibility_off,
                      ),
                      onPressed: () {
                        setState(() => hidePassword = !hidePassword);
                      },
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 25),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : signup,
                    child: Text(
                      isLoading ? 'Creating Account...' : 'Sign Up',
                    ),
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

// --------------------------------------------------
// DASHBOARD
// --------------------------------------------------

class DashboardScreen extends StatelessWidget {
  final String patientName;

  const DashboardScreen({
    super.key,
    this.patientName = 'Patient',
  });

  Future<void> logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();

    if (!context.mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  Widget serviceCard(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    Widget screen,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => screen),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: teal, size: 38),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MediConnect'),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: () => logout(context),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hello, $patientName!',
              style: const TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: teal,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your personal healthcare assistant.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 25),
            const Text(
              'Our Services',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.15,
              children: [
                serviceCard(
                  context,
                  Icons.upload_file,
                  'Medical Reports',
                  'Upload your reports',
                  const ReportScreen(),
                ),
                serviceCard(
                  context,
                  Icons.smart_toy,
                  'AI Analyzer',
                  'Understand your reports',
                  const ReportScreen(),
                ),
                serviceCard(
                  context,
                  Icons.folder_open,
                  'My Saved Reports',
                  'View saved reports',
                  const SavedReportsScreen(),
                ),
                serviceCard(
                  context,
                  Icons.search,
                  'Find Doctors',
                  'Explore specialists',
                  const DoctorScreen(),
                ),
                serviceCard(
                  context,
                  Icons.calendar_month,
                  'Appointments',
                  'Manage bookings',
                  const AppointmentScreen(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}


class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  String? fileName;
  String? fileSize;
  Uint8List? fileBytes;
  dynamic savedReportKey;
  String? analysis;

  bool isLoading = false;
  bool isAnalyzing = false;
  bool isUploading = false;
  bool shareWithDoctor = false;

  bool get isPdf =>
      fileName?.toLowerCase().endsWith('.pdf') ?? false;

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> pickReport() async {
    setState(() => isLoading = true);

    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg'],
      );

      if (file == null) return;

      final bytes = await file.readAsBytes();
      final uid = FirebaseAuth.instance.currentUser?.uid;

      if (uid == null) {
        showMessage('Please login again.');
        return;
      }

      final box = Hive.box('saved_reports');

      final key = await box.add({
        'uid': uid,
        'name': file.name,
        'bytes': bytes.toList(),
        'size': bytes.length,
        'extension': file.name.split('.').last.toLowerCase(),
        'createdAt': DateTime.now().toIso8601String(),
      });

      if (!mounted) return;

      setState(() {
        fileName = file.name;
        fileBytes = bytes;
        savedReportKey = key;
        fileSize = '${(bytes.length / 1024).toStringAsFixed(1)} KB';
        analysis = null;
        shareWithDoctor = false;
      });

      showMessage('Report saved on this device.');
    } catch (e) {
      if (mounted) showMessage('File selection failed: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> analyzeReport() async {
    if (fileBytes == null || fileName == null) {
      showMessage('Please choose a report first.');
      return;
    }

    setState(() {
      isAnalyzing = true;
      analysis = null;
    });

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('http://127.0.0.1:8000/analyze-report'),
      );

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          fileBytes!,
          filename: fileName!,
        ),
      );

      final streamedResponse = await request.send().timeout(
        const Duration(minutes: 3),
      );

      final response = await http.Response.fromStream(streamedResponse);
      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        if (!mounted) return;

        setState(() {
          analysis = data['analysis']?.toString() ??
              'No analysis was returned.';
        });
      } else {
        throw Exception(data['detail'] ?? 'Report analysis failed.');
      }
    } catch (e) {
      if (mounted) showMessage('Analysis failed: $e');
    } finally {
      if (mounted) setState(() => isAnalyzing = false);
    }
  }

  Future<void> uploadReport() async {
    if (!isPdf || fileBytes == null || fileName == null) {
      showMessage('Please select a PDF report.');
      return;
    }

    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      showMessage('Please login again.');
      return;
    }

    setState(() => isUploading = true);

    try {
      final idToken = await currentUser.getIdToken(true);

      if (idToken == null) {
        throw Exception('Could not verify your login.');
      }

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('http://127.0.0.1:8000/reports/upload'),
      );

      request.headers['Authorization'] = 'Bearer $idToken';

      request.fields['share_with_doctors'] =
          shareWithDoctor ? 'true' : 'false';

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          fileBytes!,
          filename: fileName!,
        ),
      );

      final streamedResponse = await request.send().timeout(
        const Duration(minutes: 2),
      );

      final response = await http.Response.fromStream(streamedResponse);
      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        if (!mounted) return;

        final count = data['sharedDoctorCount'] ?? 0;

        showMessage(
          shareWithDoctor
              ? 'Report uploaded. Shared with $count connected doctor(s).'
              : 'Report uploaded privately. It is not shared with doctors.',
        );

        setState(() {
          shareWithDoctor = false;
        });
      } else {
        throw Exception(data['detail'] ?? 'Report upload failed.');
      }
    } catch (e) {
      if (mounted) showMessage('Upload failed: $e');
    } finally {
      if (mounted) setState(() => isUploading = false);
    }
  }

  Future<void> deleteSelectedReport() async {
    if (savedReportKey == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Report?'),
        content: const Text(
          'This report will be deleted from this device. '
          'A previously uploaded server copy will not be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await Hive.box('saved_reports').delete(savedReportKey);

      if (!mounted) return;

      setState(() {
        fileName = null;
        fileSize = null;
        fileBytes = null;
        savedReportKey = null;
        analysis = null;
        shareWithDoctor = false;
      });

      showMessage('Report deleted from this device.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Medical Report Analyzer'),
        actions: [
          IconButton(
            tooltip: 'My Saved Reports',
            icon: const Icon(Icons.folder_open),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const SavedReportsScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 650),
              child: Column(
                children: [
                  const SizedBox(height: 15),
                  const Icon(
                    Icons.health_and_safety,
                    color: teal,
                    size: 65,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Understand Your Health Reports',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Upload your medical report for an AI-powered explanation.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 28),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(25),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: teal),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.cloud_upload_outlined,
                          color: teal,
                          size: 60,
                        ),
                        const SizedBox(height: 15),
                        const Text(
                          'Upload Medical Report',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text('PDF, JPG and PNG supported'),
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: isLoading ? null : pickReport,
                          icon: const Icon(Icons.attach_file),
                          label: Text(
                            isLoading ? 'Please wait...' : 'Choose File',
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (fileName != null) ...[
                    const SizedBox(height: 22),
                    Card(
                      child: ListTile(
                        leading: const Icon(
                          Icons.description,
                          color: teal,
                        ),
                        title: Text(
                          fileName!,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(fileSize ?? ''),
                        trailing: const Icon(
                          Icons.check_circle,
                          color: Colors.green,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (isPdf)
                      Card(
                        child: CheckboxListTile(
                          value: shareWithDoctor,
                          onChanged: (value) {
                            setState(() {
                              shareWithDoctor = value ?? false;
                            });
                          },
                          activeColor: teal,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: const Text(
                            'Share this report with my connected doctor',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Your doctor can view the original PDF only '
                            'if you give permission and the connection is active.',
                          ),
                        ),
                      ),
                    if (!isPdf)
                      const Text(
                        'Doctor sharing is available for PDF files only.',
                        style: TextStyle(color: Colors.orange),
                      ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: isAnalyzing ? null : analyzeReport,
                            icon: const Icon(Icons.auto_awesome),
                            label: Text(
                              isAnalyzing ? 'Analyzing...' : 'Analyze Report',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        IconButton(
                          tooltip: 'Delete selected report',
                          onPressed: (isAnalyzing || isUploading)
                              ? null
                              : deleteSelectedReport,
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                          ),
                        ),
                      ],
                    ),
                    if (isPdf) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: isUploading ? null : uploadReport,
                          icon: const Icon(Icons.cloud_upload),
                          label: Text(
                            isUploading
                                ? 'Uploading...'
                                : shareWithDoctor
                                    ? 'Upload & Share with Doctor'
                                    : 'Upload Privately',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: teal,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                          ),
                        ),
                      ),
                    ],
                  ],
                  if (isAnalyzing) ...[
                    const SizedBox(height: 25),
                    const CircularProgressIndicator(color: teal),
                    const SizedBox(height: 12),
                    const Text('AI is analyzing your report...'),
                  ],
                  if (isUploading) ...[
                    const SizedBox(height: 15),
                    const CircularProgressIndicator(color: teal),
                    const SizedBox(height: 10),
                    const Text('Uploading your report securely...'),
                  ],
                  if (analysis != null) ...[
                    const SizedBox(height: 25),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: teal),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.auto_awesome, color: teal),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'AI Report Analysis',
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 25),
                          SelectableText(
                            analysis!,
                            style: const TextStyle(height: 1.6),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 30),
                  const Text(
                    'Your uploaded report is saved locally on this device. '
                    'AI explanations are informational and do not replace '
                    'professional medical advice.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// SAVED REPORTS SCREEN
// --------------------------------------------------

class SavedReportsScreen extends StatelessWidget {
  const SavedReportsScreen({super.key});

  String formatDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');

    if (date == null) return 'Date unavailable';

    return date.toLocal().toString().split('.').first;
  }

  String formatSize(dynamic value) {
    final size = (value as num?)?.toInt() ?? 0;

    if (size >= 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(2)} MB';
    }

    return '${(size / 1024).toStringAsFixed(1)} KB';
  }

  Future<void> deleteReport(
    BuildContext context,
    dynamic key,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Report?'),
        content: const Text(
          'Are you sure you want to delete this saved report?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await Hive.box('saved_reports').delete(key);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Saved Reports')),
        body: const Center(child: Text('Please login again.')),
      );
    }

    final box = Hive.box('saved_reports');

    return Scaffold(
      appBar: AppBar(title: const Text('My Saved Reports')),
      body: ValueListenableBuilder(
        valueListenable: box.listenable(),
        builder: (context, reportBox, child) {
          final entries = reportBox.toMap().entries.where((entry) {
            final record = entry.value;
            return record is Map && record['uid'] == uid;
          }).toList();

          entries.sort((a, b) {
            final dateA = DateTime.tryParse(
              a.value['createdAt']?.toString() ?? '',
            );
            final dateB = DateTime.tryParse(
              b.value['createdAt']?.toString() ?? '',
            );

            return (dateB ?? DateTime(2000))
                .compareTo(dateA ?? DateTime(2000));
          });

          if (entries.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(25),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.folder_open,
                      size: 75,
                      color: teal,
                    ),
                    SizedBox(height: 18),
                    Text(
                      'No Saved Reports Yet',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 10),
                    Text(
                      'Your uploaded medical reports will appear here.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final entry = entries[index];
              final record = Map<String, dynamic>.from(entry.value);

              final name = record['name']?.toString() ?? 'Report';
              final extension =
                  record['extension']?.toString().toLowerCase() ?? '';

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: Icon(
                    extension == 'pdf'
                        ? Icons.picture_as_pdf
                        : Icons.image,
                    color: teal,
                    size: 32,
                  ),
                  title: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${formatSize(record['size'])} • '
                    '${formatDate(record['createdAt'])}',
                  ),
                  onTap: () {
                    try {
                      final bytes = Uint8List.fromList(
                        List<int>.from(record['bytes']),
                      );

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SavedReportViewerScreen(
                            name: name,
                            bytes: bytes,
                            extension: extension,
                          ),
                        ),
                      );
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Could not open report: $e'),
                        ),
                      );
                    }
                  },
                  trailing: IconButton(
                    tooltip: 'Delete',
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Colors.red,
                    ),
                    onPressed: () {
                      deleteReport(context, entry.key);
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// --------------------------------------------------
// SAVED REPORT VIEWER - PDFX
// --------------------------------------------------

class SavedReportViewerScreen extends StatefulWidget {
  final String name;
  final Uint8List bytes;
  final String extension;

  const SavedReportViewerScreen({
    super.key,
    required this.name,
    required this.bytes,
    required this.extension,
  });

  @override
  State<SavedReportViewerScreen> createState() =>
      _SavedReportViewerScreenState();
}

class _SavedReportViewerScreenState
    extends State<SavedReportViewerScreen> {
  PdfControllerPinch? pdfController;
  String? pdfError;

  @override
  void initState() {
    super.initState();

    if (widget.extension.toLowerCase() == 'pdf') {
      pdfController = PdfControllerPinch(
        document: PdfDocument.openData(widget.bytes),
      );
    }
  }

  @override
  void dispose() {
    pdfController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPdf = widget.extension.toLowerCase() == 'pdf';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.name,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: isPdf
          ? PdfViewPinch(
              controller: pdfController!,
              onDocumentError: (error) {
                debugPrint('PDF ERROR: $error');
                if (mounted) {
                  setState(() {
                    pdfError = error.toString();
                  });
                }
              },
            )
          : Center(
              child: InteractiveViewer(
                child: Image.memory(
                  widget.bytes,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return const Center(
                      child: Text('Unable to display this image.'),
                    );
                  },
                ),
              ),
            ),
    );
  }
}

// --------------------------------------------------
// DOCTOR SCREEN
// --------------------------------------------------



class DoctorScreen extends StatelessWidget {
  const DoctorScreen({super.key});

  static const String doctorUid = 'tbWaPCHSpMOI0LMmQl5E9KrjqbR2';

  Future<void> _shareAccess(BuildContext context) async {
    final patient = FirebaseAuth.instance.currentUser;

    if (patient == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login first.')),
      );
      return;
    }

    final accessId = '${doctorUid}_${patient.uid}';

    try {
      await FirebaseFirestore.instance
          .collection('doctor_patient_access')
          .doc(accessId)
          .set({
        'doctorUid': doctorUid,
        'patientUid': patient.uid,
        'status': 'active',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Profile access shared successfully with Dr. Ahmed Khan!',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } on FirebaseException catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Firestore error: ${e.code} - ${e.message}'),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Find Doctors'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DoctorCard(
            name: 'Dr. Ahmed Khan',
            specialty: 'General Physician',
            experience: '8 years experience',
            onShare: () => _shareAccess(context),
          ),
        ],
      ),
    );
  }
}

class DoctorCard extends StatelessWidget {
  final String name;
  final String specialty;
  final String experience;
  final VoidCallback onShare;

  const DoctorCard({
    super.key,
    required this.name,
    required this.specialty,
    required this.experience,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: Color(0xFFE0F2F1),
                  child: Icon(
                    Icons.person,
                    color: teal,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(specialty),
                      Text(
                        experience,
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.verified_user,
                  color: teal,
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onShare,
                icon: const Icon(Icons.lock_open),
                label: const Text('Share My Profile Access'),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'You control access to your basic patient profile. '
              'Medical reports are not shared through this feature.',
              style: TextStyle(
                fontSize: 11,
                color: Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class AppointmentScreen extends StatefulWidget {
  const AppointmentScreen({super.key});

  @override
  State<AppointmentScreen> createState() => _AppointmentScreenState();
}

class _AppointmentScreenState extends State<AppointmentScreen> {
  DateTime? selectedDate;
  bool loading = false;

  // Registered doctor
  static const String doctorUid =
      'tbWaPCHSpMOI0LMmQl5E9KrjqbR2';

  static const String doctorName = 'Dr. Ahmed Khan';

  Future<void> chooseDate() async {
    final now = DateTime.now();

    final date = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );

    if (date != null) {
      setState(() => selectedDate = date);
    }
  }

  Future<void> bookAppointment() async {
    final patient = FirebaseAuth.instance.currentUser;

    if (patient == null) {
      return;
    }

    if (selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an appointment date.'),
        ),
      );
      return;
    }

    setState(() => loading = true);

    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .add({
        'patientUid': patient.uid,
        'doctorUid': doctorUid,
        'doctorName': doctorName,
        'appointmentDate': Timestamp.fromDate(
          DateTime(
            selectedDate!.year,
            selectedDate!.month,
            selectedDate!.day,
          ),
        ),
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      setState(() {
        selectedDate = null;
        loading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Appointment request submitted successfully!'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() => loading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Appointment booking failed: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final patient = FirebaseAuth.instance.currentUser;

    if (patient == null) {
      return const Scaffold(
        body: Center(child: Text('Please login first.')),
      );
    }

    final appointmentQuery = FirebaseFirestore.instance
        .collection('appointments')
        .where('patientUid', isEqualTo: patient.uid);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Appointments'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Icon(
            Icons.calendar_month,
            color: teal,
            size: 60,
          ),
          const SizedBox(height: 15),
          const Text(
            'Book an Appointment',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 25),

          // Doctor information
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFE0F2F1),
                child: Icon(Icons.person, color: teal),
              ),
              title: const Text(
                doctorName,
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text('Registered Doctor'),
              trailing: const Icon(
                Icons.verified,
                color: teal,
              ),
            ),
          ),

          const SizedBox(height: 16),

          OutlinedButton.icon(
            onPressed: chooseDate,
            icon: const Icon(Icons.calendar_today),
            label: Text(
              selectedDate == null
                  ? 'Select Appointment Date'
                  : '${selectedDate!.day}/${selectedDate!.month}/${selectedDate!.year}',
            ),
          ),

          const SizedBox(height: 18),

          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: loading ? null : bookAppointment,
              child: loading
                  ? const CircularProgressIndicator()
                  : const Text('Book Appointment'),
            ),
          ),

          const SizedBox(height: 35),

          const Text(
            'My Appointments',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 12),

          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: appointmentQuery.snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState ==
                  ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              if (snapshot.hasError) {
                return Text(
                  'Unable to load appointments: ${snapshot.error}',
                );
              }

              final appointments = snapshot.data?.docs ?? [];

              if (appointments.isEmpty) {
                return const Text(
                  'No appointments booked yet.',
                  style: TextStyle(color: Colors.black54),
                );
              }

              return Column(
                children: appointments.map((doc) {
                  final data = doc.data();

                  final date = (data['appointmentDate'] as Timestamp)
                      .toDate();

                  final status = data['status'] ?? 'pending';

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      leading: const Icon(
                        Icons.event_available,
                        color: teal,
                      ),
                      title: const Text(
                        doctorName,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        'Date: ${date.day}/${date.month}/${date.year}\n'
                        'Status: ${status.toString().toUpperCase()}',
                      ),
                      isThreeLine: true,
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
