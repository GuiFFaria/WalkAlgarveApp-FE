import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

class AppTabBarWidget extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const AppTabBarWidget({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: AppTheme.topCorners(24),
        shadows: const [
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 20,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: Material(
        color: colors.surface,
        shape: AppTheme.topCorners(
          24,
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: onSelected,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.explore_outlined),
              label: translations.explore,
            ),
            NavigationDestination(
              icon: const Icon(Icons.favorite_border),
              label: translations.favorites,
            ),
            NavigationDestination(
              icon: const Icon(Icons.history),
              label: translations.history,
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline),
              label: translations.profile,
            ),
          ],
        ),
      ),
    );
  }
}
