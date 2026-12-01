import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'core/app_state.dart';
import 'core/theme/volt_theme.dart';
import 'ui/core/router/app_router.dart';

class GymGridApp extends StatefulWidget {
  const GymGridApp({super.key, required this.deps});

  final AppDependencies deps;

  @override
  State<GymGridApp> createState() => _GymGridAppState();
}

class _GymGridAppState extends State<GymGridApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = createAppRouter(widget.deps.session);
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      deps: widget.deps,
      child: ListenableBuilder(
        listenable: widget.deps.session,
        builder: (context, _) {
          return MaterialApp.router(
            title: 'GymGrid',
            debugShowCheckedModeBanner: false,
            theme: VoltTheme.light(),
            darkTheme: VoltTheme.dark(),
            themeMode: widget.deps.session.themeMode,
            routerConfig: _router,
            builder: (context, child) {
              if (child == null) return const SizedBox.shrink();
              final mq = MediaQuery.of(context);
              final rawScale = mq.textScaler.scale(14) / 14.0;
              final widthRatio = mq.size.width < 600
                  ? (mq.size.width / 390.0).clamp(0.84, 1.04)
                  : 1.0;
              final normalized = (rawScale.clamp(0.90, 1.14) * widthRatio).clamp(0.84, 1.12);
              return MediaQuery(
                data: mq.copyWith(textScaler: TextScaler.linear(normalized)),
                child: child,
              );
            },
          );
        },
      ),
    );
  }
}
