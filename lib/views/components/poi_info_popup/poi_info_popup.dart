import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/square_icon_button/square_icon_button_widget.dart';
import 'package:walk_algarve_app/views/helpers/poi_messages_store.dart';
import 'package:walk_algarve_app/views/helpers/translations_helper.dart';

enum _PoiTab { about, fauna, flora, geology, messages }

/// The sheet about one point of interest. Give it a key per point, so that the
/// selected tab and the messages don't pass on to another one.
class PoiInfoPopup extends StatefulWidget {
  final dynamic poi;

  /// The letter on the point's map marker.
  final String letter;
  final VoidCallback onClose;

  /// Renews the access token when sending or reading messages needs it.
  final Future<bool> Function() refreshToken;

  const PoiInfoPopup({
    super.key,
    required this.poi,
    required this.letter,
    required this.onClose,
    required this.refreshToken,
  });

  @override
  State<PoiInfoPopup> createState() => _PoiInfoPopupState();
}

class _PoiInfoPopupState extends State<PoiInfoPopup> {
  static const _corners = BorderRadius.vertical(top: Radius.circular(24));
  // maxLength counts what looks like one character, the server code points.
  static final _messageLimit = TextInputFormatter.withFunction((_, value) {
    const max = PoiMessagesStore.maxTextLength;
    if (value.text.runes.length <= max) return value;
    final text = String.fromCharCodes(value.text.runes.take(max));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  });

  _PoiTab _tab = _PoiTab.about;
  final TextEditingController _messageController = TextEditingController();
  final FocusNode _messageFocus = FocusNode();
  final GlobalKey _newestMessageKey = GlobalKey();
  final GlobalKey _sendErrorKey = GlobalKey();
  late final PoiMessagesStore _store = PoiMessagesStore(
    refreshToken: widget.refreshToken,
  );

  /// Null until the first reading ends.
  PoiMessagesResult? _reading;
  bool _loading = false;
  // Kept apart: a reading under way may not include them.
  final List<PoiMessage> _sent = [];
  bool _sending = false;
  PoiMessagesStatus? _sendError;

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

  void _selectTab(_PoiTab tab) {
    setState(() => _tab = tab);
    if (tab == _PoiTab.messages && _reading?.status != PoiMessagesStatus.done) {
      _loadMessages();
    }
  }

  Future<void> _loadMessages() async {
    if (_loading) return;
    setState(() => _loading = true);
    final result = await _store.load(widget.poi['id']);
    // The sheet may be gone: closed, or on another point.
    if (!mounted) return;
    setState(() {
      _loading = false;
      _reading = result;
    });
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _sendError = null;
    });
    final result = await _store.send(widget.poi['id'], text);
    if (!mounted) return;
    final sent = result.status == PoiMessagesStatus.done;
    setState(() {
      _sending = false;
      if (sent) {
        _sent.insertAll(0, result.messages);
        // Leaves what was typed while it was on its way.
        if (_messageController.text.trim() == text) _messageController.clear();
      } else {
        _sendError = result.status;
      }
    });
    _scrollTo(sent ? _newestMessageKey : _sendErrorKey);
  }

  void _scrollTo(GlobalKey key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = key.currentContext;
      if (target != null) Scrollable.ensureVisible(target);
    });
  }

  /// Newest first.
  List<PoiMessage> get _messages {
    final read = _reading?.messages ?? const <PoiMessage>[];
    final readIds = {for (final message in read) message.id};
    return [..._sent.where((m) => !readIds.contains(m.id)), ...read];
  }

  /// The height kept free below the header and tabs.
  double _minBodyHeight(BuildContext context) {
    // While typing, room for the input and a message, which grow with the text.
    if (!_messageFocus.hasFocus) return 120;
    return 100 + MediaQuery.textScalerOf(context).scale(50);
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
        onTap: () => _selectTab(tab),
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
      _PoiTab.messages => _buildSection(
        context,
        translations.user_messages,
        _buildMessages(context),
      ),
    };
  }

  List<Widget> _buildMessages(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final messages = _messages;
    final status = _reading?.status;
    // Said once when reading and sending both find the session expired.
    final repeated =
        status == PoiMessagesStatus.sessionExpired && _sendError == status;

    return [
      if (_sendError case final error? when !repeated)
        _buildError(context, switch (error) {
          PoiMessagesStatus.offline => translations.poi_message_send_offline,
          PoiMessagesStatus.sessionExpired => translations.session_expired,
          _ => translations.poi_message_send_failed,
        }, key: _sendErrorKey),
      if (_loading)
        const Padding(
          padding: EdgeInsets.all(8),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (status == PoiMessagesStatus.sessionExpired)
        _buildError(context, translations.session_expired)
      else if (status == PoiMessagesStatus.offline ||
          status == PoiMessagesStatus.failed) ...[
        _buildError(
          context,
          status == PoiMessagesStatus.offline
              ? translations.poi_messages_offline
              : translations.poi_messages_error,
        ),
        Center(
          child: TextButton(
            onPressed: _loadMessages,
            child: Text(translations.retry),
          ),
        ),
      ] else if (messages.isEmpty)
        _buildText(context, translations.poi_messages_empty),
      for (final (i, message) in messages.indexed)
        _buildBubble(context, message, key: i == 0 ? _newestMessageKey : null),
    ];
  }

  Widget _buildError(BuildContext context, String text, {Key? key}) {
    final theme = Theme.of(context);
    return Semantics(
      key: key,
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.error,
          ),
        ),
      ),
    );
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

  Widget _buildBubble(BuildContext context, PoiMessage message, {Key? key}) {
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final details = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The date moves below a long name.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              Text(
                message.author,
                style: details?.copyWith(fontWeight: FontWeight.bold),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                DateFormat.yMMMd(locale).format(message.createdAt.toLocal()),
                style: details,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(message.text, style: theme.textTheme.bodyMedium),
        ],
      ),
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
              inputFormatters: [_messageLimit],
              decoration: InputDecoration(hintText: translations.leave_message),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            icon: const Icon(Icons.send),
            tooltip: translations.send_message,
            onPressed: _sending ? null : _sendMessage,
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
