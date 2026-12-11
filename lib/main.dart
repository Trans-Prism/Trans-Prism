import 'package:flutter/material.dart';

import 'app/app_root_controller.dart';
import 'services/theme_service.dart';
import 'theme/app_themes.dart';
import 'theme/glass_theme.dart';
import 'theme/glass_tokens.dart';

export 'app/app_root_controller.dart' show appNavigatorKey, widgetTabRequest;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TransToolboxApp());
}

/// 根应用 — StatefulWidget 以响应 ThemeService 的变化
class TransToolboxApp extends StatefulWidget {
  const TransToolboxApp({super.key});

  @override
  State<TransToolboxApp> createState() => _TransToolboxAppState();
}

class _TransToolboxAppState extends State<TransToolboxApp> {
  final ThemeService _themeService = ThemeService();

  @override
  void initState() {
    super.initState();
    _themeService.load();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _themeService,
      builder: (context, _) {
        final isLiquid = _themeService.themeStyle == 'liquid';
        final isDark = _themeService.isDarkMode;
        final tokens = GlassTokens.resolve(
          isLiquid: isLiquid,
          isDark: isDark,
        );

        return GlassTheme(
          tokens: tokens,
          child: MaterialApp(
            title: 'Trans Prism',
            navigatorKey: appNavigatorKey,
            debugShowCheckedModeBanner: false,
            scrollBehavior:
                isLiquid ? const NoOverscrollScrollBehavior() : null,
            theme: isLiquid
                ? buildLiquidLightTheme(_themeService.themeColor)
                : buildLightTheme(_themeService.themeColor),
            darkTheme: isLiquid
                ? buildLiquidDarkTheme(_themeService.themeColor)
                : buildDarkTheme(_themeService.themeColor),
            themeMode: _themeService.themeMode,
            home: AppRootController(themeService: _themeService),
          ),
        );
      },
    );
  }
}
