import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../viewmodels/theme_view_model.dart';

/// Tombol pengalih tema terang/gelap untuk diletakkan di AppBar.
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeViewModel>(
      builder: (_, themeVm, _) => IconButton(
        onPressed: themeVm.toggleTheme,
        tooltip: themeVm.isDark ? 'Tema Terang' : 'Tema Gelap',
        icon: Icon(themeVm.isDark ? Icons.light_mode : Icons.dark_mode),
      ),
    );
  }
}
