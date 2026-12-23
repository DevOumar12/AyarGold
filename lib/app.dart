import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/providers.dart';
import 'core/supabase_config.dart';
import 'core/theme.dart';
import 'presentation/auth/login_screen.dart';
import 'presentation/debts_screen.dart';
import 'presentation/home_dashboard_screen.dart';
import 'presentation/purchases_sessions_screen.dart';
import 'presentation/quick_buy_screen.dart';
import 'presentation/settings_screen.dart';
import 'presentation/splash_screen.dart';
import 'presentation/subscription_locked_screen.dart';
import 'presentation/widgets/app_surface.dart';

class GoldAyarApp extends ConsumerWidget {
  const GoldAyarApp({super.key, this.showSplash = true});

  final bool showSplash;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = ref.watch(isDarkModeProvider);
    return MaterialApp(
      title: 'عيار الذهب',
      debugShowCheckedModeBanner: false,
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: showSplash
          ? const AppSplashScreen(next: AuthGate())
          : const AuthGate(),
    );
  }
}

/// بوابة المصادقة: تعرض شاشة تسجيل الدخول عند تفعيل Supabase،
/// وتسمح بالعمل المحلي المباشر عند عدم تمرير مفاتيح السحابة أثناء التطوير.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userKey = ref.watch(activeUserKeyProvider);
    if (!SupabaseConfig.isInitialized) {
      final isLocalAuthed = ref.watch(localAuthenticatedProvider);
      if (!isLocalAuthed) {
        return const LoginScreen();
      }
      ref.watch(latestMarketRateProvider);
      return HomeShell(key: ValueKey(userKey));
    }

    ref.listen<AsyncValue<AuthState>>(authStateProvider, (_, next) {
      final authState = next.valueOrNull;
      final session = authState?.session;
      if (authState?.event == AuthChangeEvent.signedIn && session != null) {
        final storage = ref.read(secureStorageProvider);
        unawaited(storage.saveSessionToken(session.accessToken));
        final email = session.user.email;
        if (email != null && email.isNotEmpty) {
          unawaited(storage.saveLastEmail(email));
        }
        ref.invalidate(mySubscriptionProvider);
      }
    });

    final authAsync = ref.watch(authStateProvider);
    final currentUser = ref.read(authRepositoryProvider).currentUser;

    final sessionUser = authAsync.maybeWhen(
      data: (state) => state.session?.user,
      orElse: () => currentUser,
    );

    if (sessionUser == null) {
      return const LoginScreen();
    }

    // التحقق من صلاحية اشتراك المحل (مع السماح بالعمل Offline عند انقطاع الشبكة)
    final subAsync = ref.watch(mySubscriptionProvider);
    final sub = subAsync.valueOrNull;
    if (sub != null && !sub.hasAccess) {
      return SubscriptionLockedScreen(subscription: sub);
    }

    // تفعيل المزامنة التلقائية وجلب آخر سعر سوق فور الدخول
    ref.watch(syncServiceProvider);
    ref.watch(latestMarketRateProvider);
    return HomeShell(key: ValueKey(sessionUser.id));
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  void _openQuickBuy() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const QuickBuyScreen(asModalPage: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomeDashboardScreen(
        onOpenQuickBuy: _openQuickBuy,
        onSwitchTab: (i) => setState(() => _index = i),
      ),
      const DebtsScreen(),
      const PurchasesSessionsScreen(showBackButton: false),
      const SettingsScreen(),
    ];

    return Scaffold(
      extendBody: true,
      body: SafeArea(bottom: false, child: pages[_index]),
      bottomNavigationBar: FloatingBottomNavBar(
        currentIndex: _index,
        onSelect: (i) => setState(() => _index = i),
        onCenterAdd: _openQuickBuy,
      ),
    );
  }
}
