import 'package:flutter/material.dart';
import 'package:walk_algarve_app/views/components/language_switch/language_switch_widget.dart';

class CustomAppBarWidget extends StatelessWidget
    implements PreferredSizeWidget {
  final String title;
  final String? subtitle;

  const CustomAppBarWidget({Key? key, required this.title, this.subtitle})
    : super(key: key);

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      centerTitle: true,
      title: subtitle == null
          ? Text(title)
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title),
                Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
      actions: const [LanguageSwitchWidget(), SizedBox(width: 8)],
    );
  }
}
