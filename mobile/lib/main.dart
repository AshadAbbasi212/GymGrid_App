import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final deps = AppDependencies.create();
  await deps.session.initialize();
  runApp(GymGridApp(deps: deps));
}
