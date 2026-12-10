import 'package:flutter/material.dart';

/// Still shapes standing in for a list that has nothing to show yet.
class ListSkeletonWidget extends StatelessWidget {
  /// For lists of photo cards.
  const ListSkeletonWidget.cards({
    super.key,
    this.padding = const EdgeInsets.fromLTRB(20, 0, 20, 4),
  }) : _photoHeight = 160;

  /// For lists of text rows.
  const ListSkeletonWidget.rows({
    super.key,
    this.padding = const EdgeInsets.all(16),
  }) : _photoHeight = 0;

  final EdgeInsets padding;
  final double _photoHeight;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;

    Widget bar(double widthFactor, double height) => FractionallySizedBox(
      widthFactor: widthFactor,
      alignment: Alignment.centerLeft,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    );

    return ExcludeSemantics(
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: padding,
        itemCount: _photoHeight == 0 ? 6 : 3,
        itemBuilder: (context, _) => Card(
          margin: EdgeInsets.only(bottom: _photoHeight == 0 ? 12 : 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_photoHeight > 0)
                ColoredBox(
                  color: color,
                  child: SizedBox(height: _photoHeight),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    bar(0.6, 18),
                    const SizedBox(height: 10),
                    bar(0.4, 14),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
