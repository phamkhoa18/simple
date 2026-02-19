import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'theme/app_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home/main_shell.dart';
import 'services/auth_api_service.dart';
import 'services/mesibo_service.dart';
import 'services/chat_message_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
    ),
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Simple',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const _SplashAndAuth(),
      routes: {
        '/login': (context) => const LoginScreen(),
      },
    );
  }
}

/// Màn đầu: kiểm tra session Mesibo -> MainShell nếu đã login, không thì Login.
class _SplashAndAuth extends StatefulWidget {
  const _SplashAndAuth();

  @override
  State<_SplashAndAuth> createState() => _SplashAndAuthState();
}

class _SplashAndAuthState extends State<_SplashAndAuth> {
  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    await ChatMessageStore.instance.init();
    final hasToken = await MesiboService.instance.hasStoredToken();
    if (!mounted) return;
    if (hasToken) {
      bool ok = await MesiboService.instance.restoreSession();
      if (!mounted) return;
      if (!ok) {
        final address = await MesiboService.instance.getStoredAddress();
        if (address != null && address.isNotEmpty) {
          final result = await AuthApiService.instance.getMesiboToken(address);
          if (!mounted) return;
          if (result.success) {
            ok = await MesiboService.instance.init(
              token: result.token,
              address: result.address,
              uid: result.uid,
              appId: result.appId,
            );
          }
        }
      }
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const MainShell()),
        );
        return;
      }
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.chat_bubble_rounded, size: 64, color: AppTheme.primaryAccent),
            const SizedBox(height: 16),
            Text(
              'Simple',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppTheme.primaryDark,
              ),
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(color: AppTheme.primaryAccent),
          ],
        ),
      ),
    );
  }
}
