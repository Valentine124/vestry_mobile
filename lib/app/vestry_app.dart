import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_router.dart';
import '../theme/vestry_theme.dart';

class VestryApp extends ConsumerWidget {
  const VestryApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Vestry',
      debugShowCheckedModeBanner: false,
      theme: VestryTheme.light(),
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
