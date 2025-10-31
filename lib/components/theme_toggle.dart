import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/theme_state.dart';

class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeState>(
      builder: (context, themeState, child) {
        return IconButton(
          icon: Icon(
            themeState.isDarkMode ? Icons.light_mode : Icons.dark_mode,
            color: Theme.of(context).colorScheme.primary,
          ),
          onPressed: () {
            themeState.toggleTheme();
          },
          tooltip: themeState.isDarkMode ? 'Switch to Light Mode' : 'Switch to Dark Mode',
        );
      },
    );
  }
} 