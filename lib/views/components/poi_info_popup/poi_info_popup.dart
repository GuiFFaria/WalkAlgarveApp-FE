import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/square_icon_button/square_icon_button_widget.dart';
import 'package:walk_algarve_app/views/helpers/translations_helper.dart';

enum _PoiTab { about, fauna, flora, geology, messages }

/// The sheet about one point of interest. Give it a key per point, so that the
/// selected tab and the messages don't pass on to another one.
class PoiInfoPopup extends StatefulWidget {
  final dynamic poi;

  /// The letter on the point's map marker.
  final String letter;
  final VoidCallback onClose;

  const PoiInfoPopup({
    super.key,
    required this.poi,
    required this.letter,
    required this.onClose,
  });

  @override
  State<PoiInfoPopup> createState() => _PoiInfoPopupState();
}

class _PoiInfoPopupState extends State<PoiInfoPopup> {
  static const _corners = BorderRadius.vertical(top: Radius.circular(24));

  _PoiTab _tab = _PoiTab.about;
  final TextEditingController _messageController = TextEditingController();
  final FocusNode _messageFocus = FocusNode();
  final GlobalKey _newestMessageKey = GlobalKey();
  final List<String> _messages = [];

  @override
  void initState() {
    super.initState();
    _messageFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _messageController.dispose();
    _messageFocus.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final message = _messageController.text.trim();
    if (message.isEmpty) return;
    setState(() {
      _messages.add(message);
      _messageController.clear();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final newest = _newestMessageKey.currentContext;
      if (newest == null) return;
      Scrollable.ensureVisible(
        newest,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  /// The height kept free below the header and tabs.
  double _minBodyHeight(BuildContext context) {
    // While typing, room for the input and a message, which grow with the text.
    if (!_messageFocus.hasFocus) return 120;
    return 100 + MediaQuery.textScalerOf(context).scale(40);
  }

  String _translated(String field, {String fallback = ''}) {
    final value = TranslationHelper.getValue(
      widget.poi,
      Localizations.localeOf(context).languageCode,
      field,
    ).trim();
    return value.isEmpty ? fallback : value;
  }

  String _tabLabel(_PoiTab tab, AppLocalizations translations) {
    return switch (tab) {
      _PoiTab.about => translations.about,
      _PoiTab.fauna => translations.fauna,
      _PoiTab.flora => translations.flora,
      _PoiTab.geology => translations.geology,
      _PoiTab.messages => translations.messages,
    };
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final preferredHeight = math.min(
      470.0,
      math.max(360.0, screenHeight * 0.56),
    );

    return LayoutBuilder(
      builder: (context, constraints) => Material(
        color: Theme.of(context).colorScheme.surface,
        elevation: 20,
        shape: const RoundedRectangleBorder(borderRadius: _corners),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: double.infinity,
          // Shrinks to what the keyboard leaves free.
          height: math.min(preferredHeight, constraints.maxHeight),
          child: SafeArea(
            top: false,
            child: LayoutBuilder(builder: _buildLayout),
          ),
        ),
      ),
    );
  }

  Widget _buildLayout(BuildContext context, BoxConstraints constraints) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Scrolls only when large text and the keyboard leave too little room.
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: math.max(
              0,
              constraints.maxHeight - _minBodyHeight(context),
            ),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHandle(context),
                _buildHeader(context),
                _buildTabs(context),
                const Divider(height: 1, thickness: 1),
              ],
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            // Each tab starts at its top.
            key: ValueKey(_tab),
            padding: const EdgeInsets.all(16),
            child: _buildContent(context),
          ),
        ),
        if (_tab == _PoiTab.messages) _buildMessageInput(context),
      ],
    );
  }

  Widget _buildHandle(BuildContext context) {
    return Center(
      child: Container(
        width: 36,
        height: 4,
        margin: const EdgeInsets.only(top: 8, bottom: 4),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.outlineVariant,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                widget.letter,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _translated('name', fallback: translations.poi_default_name),
              style: theme.textTheme.titleLarge,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          SquareIconButtonWidget(
            icon: Icons.close,
            tooltip: translations.close,
            onPressed: widget.onClose,
          ),
        ],
      ),
    );
  }

  // Wraps rather than scrolls, so every tab stays in sight with large text.
  Widget _buildTabs(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        children: [for (final tab in _PoiTab.values) _buildTab(context, tab)],
      ),
    );
  }

  Widget _buildTab(BuildContext context, _PoiTab tab) {
    final theme = Theme.of(context);
    final selected = tab == _tab;

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: () => setState(() => _tab = tab),
        child: Container(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                width: 3,
                color: selected
                    ? theme.colorScheme.primary
                    : Colors.transparent,
              ),
            ),
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              _tabLabel(tab, AppLocalizations.of(context)!),
              style: theme.textTheme.labelLarge?.copyWith(
                fontSize: 13,
                color: selected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final translations = AppLocalizations.of(context)!;

    return switch (_tab) {
      _PoiTab.about => _buildText(
        context,
        _translated('description', fallback: translations.no_description),
      ),
      _PoiTab.fauna || _PoiTab.flora || _PoiTab.geology => _buildSection(
        context,
        _tabLabel(_tab, translations),
        [
          // The tab names are also the API's field names.
          _buildText(
            context,
            _translated(_tab.name, fallback: translations.no_info),
          ),
        ],
      ),
      _PoiTab.messages => _buildSection(context, translations.user_messages, [
        for (final (i, message) in _messages.indexed)
          _buildBubble(
            context,
            message,
            key: i == _messages.length - 1 ? _newestMessageKey : null,
          ),
      ]),
    };
  }

  Widget _buildSection(
    BuildContext context,
    String title,
    List<Widget> children,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ...children,
      ],
    );
  }

  Widget _buildText(BuildContext context, String text) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }

  Widget _buildBubble(BuildContext context, String message, {Key? key}) {
    final theme = Theme.of(context);
    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(message, style: theme.textTheme.bodyMedium),
    );
  }

  Widget _buildMessageInput(BuildContext context) {
    final translations = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              focusNode: _messageFocus,
              decoration: InputDecoration(hintText: translations.leave_message),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            icon: const Icon(Icons.send),
            tooltip: translations.send_message,
            onPressed: _sendMessage,
            style: IconButton.styleFrom(
              fixedSize: const Size(52, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
