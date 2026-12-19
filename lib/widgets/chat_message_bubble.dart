import 'story_composer.dart';
import 'chat/story_choice_panel.dart';
import 'chat/bubble_appearance.dart';
import '../services/inline_theater_contract.dart';
import '../services/narrative_content.dart';
import '../services/html_interaction_bridge.dart';
import '../services/runnable_html_sandbox.dart';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'story_markdown.dart';
import '../services/story_markdown_document.dart';

import '../models/bubble_style.dart';
import '../models/chat_message.dart';
import '../models/npc_profile.dart';
import '../services/file_download_service.dart';
import '../services/message_content_parser.dart';
import '../models/edition.dart';
import '../screens/edition/library.dart';
import '../theme/app_theme.dart';
import 'character_avatar.dart';
import 'gameplay_turn_feedback.dart';
import 'runnable_code_preview.dart';

export 'chat/bubble_appearance.dart' show BubbleFramePreview;

class ChatMessageBubble extends StatefulWidget {
  static List<Color> assistantBackgrounds(
          String frameId, BubbleStyleSpec? custom) =>
      BubbleAppearance.assistantBackgrounds(frameId, custom);

  const ChatMessageBubble({
    this.reading,
    this.chapter,
    this.editionTheme = 'sakura',
    super.key,
    required this.message,
    required this.assistantName,
    this.isStreaming = false,
    this.streamingTextEnabled = true,
    this.streamingElapsedSeconds = 0,
    this.onCopy,
    this.onEdit,
    this.onQuote,
    this.onRefreshChoices,
    this.onRewrite,
    this.onRememberFact,
    this.onDelete,
    this.onRegenerate,
    this.onBeautifyPanel,
    this.onRepairFormat,
    this.onCreateBranch,
    this.onToggleBookmark,
    this.onExcerpt,
    this.onChoicesSelected,
    this.onPreviewChoice,
    this.onResetChoices,
    this.onHtmlActionSelected,
    this.npcProfiles = const <NpcProfile>[],
    this.onGroupChatMention,
    this.onGroupChatReply,
    this.equippedFrameId = 'frame_default',
    this.equippedStickerId = 'sticker_none',
    this.customBubbleStyle,
    this.showExportSelection = false,
    this.exportSelected = false,
    this.onToggleExport,
    this.showBatchSelection = false,
    this.batchSelected = false,
    this.onToggleBatchSelection,
    this.onSelectMultiple,
    this.deferHtmlPreview = false,
  });

  final ChatMessage message;
  final ReadingPreferences? reading;
  final EditionMap? chapter;
  final String editionTheme;
  final String assistantName;
  final bool isStreaming;
  final bool streamingTextEnabled;
  final int streamingElapsedSeconds;
  final VoidCallback? onCopy;
  final VoidCallback? onEdit;
  final ValueChanged<String?>? onQuote;
  final VoidCallback? onRefreshChoices;
  final ValueChanged<String?>? onRewrite;
  final VoidCallback? onRememberFact;
  final VoidCallback? onDelete;
  final VoidCallback? onRegenerate;
  final VoidCallback? onBeautifyPanel;
  final VoidCallback? onRepairFormat;
  final VoidCallback? onCreateBranch;
  final VoidCallback? onToggleBookmark;
  final ValueChanged<String>? onExcerpt;
  final ValueChanged<List<String>>? onChoicesSelected;
  final Future<void> Function(MessageChoice choice)? onPreviewChoice;
  final VoidCallback? onResetChoices;
  final ValueChanged<String>? onHtmlActionSelected;
  final List<NpcProfile> npcProfiles;
  final ValueChanged<GroupChatMessage>? onGroupChatMention;
  final ValueChanged<GroupChatMessage>? onGroupChatReply;
  final String equippedFrameId;
  final String equippedStickerId;
  final BubbleStyleSpec? customBubbleStyle;
  final bool showExportSelection;
  final bool exportSelected;
  final ValueChanged<bool>? onToggleExport;
  final bool showBatchSelection;
  final bool batchSelected;
  final ValueChanged<bool>? onToggleBatchSelection;
  final VoidCallback? onSelectMultiple;
  final bool deferHtmlPreview;

  @override
  State<ChatMessageBubble> createState() => _ChatMessageBubbleState();
}

class _ChatMessageBubbleState extends State<ChatMessageBubble> {
  String? _storySelectedText;
  bool _hovered = false;

  bool get _showSelection =>
      widget.showExportSelection || widget.showBatchSelection;

  bool get _selectionValue =>
      widget.showExportSelection ? widget.exportSelected : widget.batchSelected;

  ValueChanged<bool>? get _selectionHandler => widget.showExportSelection
      ? widget.onToggleExport
      : widget.onToggleBatchSelection;

  bool get _shouldHideActions => widget.isStreaming;

  bool get _supportsHoverActions {
    if (kIsWeb) {
      return true;
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
      case TargetPlatform.linux:
        return true;
      case TargetPlatform.android:
      case TargetPlatform.iOS:
      case TargetPlatform.fuchsia:
        return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUser = widget.message.role == ChatRole.user;
    final content =
        isUser ? _buildUserBubble(context) : _buildAssistantFlow(context);
    if (widget.reading?.novel != true) return content;
    return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 790),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.chapter != null)
                    ChapterPlate(
                        chapter: widget.chapter!, theme: widget.editionTheme),
                  content
                ])));
  }

  Widget _buildUserBubble(BuildContext context) {
    final theme = Theme.of(context);
    final userTextColor = AppTheme.isBasicPaletteMode
        ? AppTheme.textMain
        : AppTheme.isPastureMode
            ? const Color(0xFF274C55)
            : AppTheme.isTerminalMode
                ? const Color(0xFFE6EEF4)
                : Colors.white;
    final userTimestampColor = AppTheme.isBasicPaletteMode
        ? AppTheme.textMuted
        : AppTheme.isPastureMode
            ? const Color(0xFF537074)
            : AppTheme.isTerminalMode
                ? const Color(0xFFB8C5CE)
                : Colors.white.withValues(alpha: 0.82);
    final maxBubbleWidth = min(MediaQuery.sizeOf(context).width * 0.82, 780.0);
    final showActions = !_shouldHideActions &&
        !_showSelection &&
        _hovered &&
        _supportsHoverActions;
    final bubbleStyle = BubbleAppearance.forFrame(
      widget.equippedFrameId,
      isUser: true,
      selected: _selectionValue,
      customStyle: widget.customBubbleStyle,
    );
    final customTextColor = widget.customBubbleStyle?.textFor(true);

    return Align(
      alignment: Alignment.centerRight,
      child: MouseRegion(
        onEnter: _supportsHoverActions
            ? (_) => setState(() => _hovered = true)
            : null,
        onExit: _supportsHoverActions
            ? (_) => setState(() => _hovered = false)
            : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxBubbleWidth),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              gradient: bubbleStyle.gradient ??
                  LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: AppTheme.isBasicPaletteMode
                        ? <Color>[
                            Colors.white.withValues(alpha: 0.86),
                            AppTheme.activePrimary.withValues(alpha: 0.18),
                            AppTheme.activeAccent.withValues(alpha: 0.12),
                          ]
                        : <Color>[
                            AppTheme.activePrimary.withValues(alpha: 0.78),
                            AppTheme.activeSecondary.withValues(alpha: 0.50),
                            AppTheme.activeAccent.withValues(alpha: 0.42),
                          ],
                  ),
              borderRadius: bubbleStyle.borderRadius,
              border: Border.all(
                color: bubbleStyle.borderColor,
                width: bubbleStyle.borderWidth,
              ),
              boxShadow: bubbleStyle.shadows,
            ),
            child: InkWell(
              onTap: _showSelection && _selectionHandler != null
                  ? () => _selectionHandler!.call(!_selectionValue)
                  : null,
              onLongPress:
                  _supportsHoverActions ? null : () => _openActionSheet(true),
              borderRadius: bubbleStyle.borderRadius,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: BubbleFrameArt(
                      frameId: widget.equippedFrameId,
                      borderRadius: bubbleStyle.borderRadius,
                      accentColor: bubbleStyle.borderColor,
                      isUser: true,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                widget.message.isBookmarked
                                    ? '${widget.message.role.label} · 书签'
                                    : widget.message.role.label,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: customTextColor ?? userTextColor,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (showActions) _buildActionBar(isUser: true),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (widget.message.quote != null)
                          TextButton.icon(
                              onPressed: () => showQuoteSource(
                                  context, widget.message.quote!),
                              icon: const Icon(Icons.format_quote, size: 16),
                              label: Text(widget.message.quote!.text,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis)),
                        SelectableText(
                          widget.message.displayContent,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            height: 1.58,
                            color: customTextColor ?? userTextColor,
                          ),
                        ),
                        if (widget.message.bookmarkNote.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _BookmarkNotePill(
                            note: widget.message.bookmarkNote.trim(),
                            color: customTextColor ?? userTextColor,
                          ),
                        ],
                        const SizedBox(height: 12),
                        if (widget.reading?.novel != true ||
                            showActions ||
                            _showSelection)
                          _FooterRow(
                            timestamp: _footerTimestamp,
                            tokenEstimate: widget.message.tokenEstimate,
                            timestampColor: userTimestampColor,
                            showSelection: _showSelection,
                            selectionValue: _selectionValue,
                            onToggleSelection: _selectionHandler,
                          ),
                      ],
                    ),
                  ),
                  CosmeticStickerBadge(
                    stickerId: widget.equippedStickerId,
                    alignment: Alignment.topRight,
                  ),
                  if (widget.customBubbleStyle?.decorationText?.isNotEmpty ==
                      true)
                    Positioned(
                      right: 12,
                      top: 10,
                      child: IgnorePointer(
                        child: Text(
                          widget.customBubbleStyle!.decorationText!,
                          style: TextStyle(
                            color: (widget.customBubbleStyle!.accentColor ??
                                    bubbleStyle.borderColor)
                                .withValues(
                              alpha:
                                  widget.customBubbleStyle!.decorationOpacity ??
                                      0.24,
                            ),
                            fontSize:
                                widget.customBubbleStyle!.decorationSize ?? 30,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _assistantTextBubble({required Widget child}) {
    if (widget.reading?.novel == true) {
      return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: child);
    }
    return AssistantTextBubble(
      frameId: widget.equippedFrameId,
      stickerId: widget.equippedStickerId,
      customStyle: widget.customBubbleStyle,
      child: child,
    );
  }

  Widget _assistantPlaceholder(BuildContext context) {
    return _assistantTextBubble(
      child: Text(
        widget.isStreaming ? AppTheme.glitchText('正在生成回复...') : '',
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppTheme.assistantBubbleTextColor,
            ),
      ),
    );
  }

  Widget _buildAssistantFlow(BuildContext context) {
    final theme = Theme.of(context);
    final parsed = MessageContentParser.parseStructured(
      _sanitizedAssistantContent,
      cache: !widget.isStreaming,
    );
    final maxWidth = min(MediaQuery.sizeOf(context).width * 0.92, 860.0);
    final showActions = !_shouldHideActions &&
        !_showSelection &&
        _hovered &&
        _supportsHoverActions;

    return Align(
      alignment: Alignment.centerLeft,
      child: MouseRegion(
        onEnter: _supportsHoverActions
            ? (_) => setState(() => _hovered = true)
            : null,
        onExit: _supportsHoverActions
            ? (_) => setState(() => _hovered = false)
            : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding:
                _showSelection ? const EdgeInsets.all(10) : EdgeInsets.zero,
            decoration: BoxDecoration(
              color: _selectionValue
                  ? Colors.white.withValues(alpha: 0.035)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: _selectionValue
                    ? AppTheme.activeSoft.withValues(alpha: 0.55)
                    : Colors.transparent,
              ),
            ),
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _showSelection && _selectionHandler != null
                  ? () => _selectionHandler!.call(!_selectionValue)
                  : null,
              onLongPress:
                  _supportsHoverActions ? null : () => _openActionSheet(false),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          widget.message.isBookmarked
                              ? '${widget.assistantName} · 书签'
                              : widget.assistantName,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: AppTheme.assistantNameTextColor,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (showActions) _buildActionBar(isUser: false),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ..._buildAssistantSegments(context, parsed),
                  GameplayTurnFeedback(
                    message: widget.message,
                    isStreaming: widget.isStreaming,
                  ),
                  if (widget.message.bookmarkNote.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _BookmarkNotePill(
                      note: widget.message.bookmarkNote.trim(),
                      color: AppTheme.assistantBubbleTextColor,
                    ),
                  ],
                  if (parsed.choices.isEmpty && widget.onRefreshChoices != null)
                    TextButton.icon(
                        onPressed: widget.onRefreshChoices,
                        icon: const Icon(Icons.refresh),
                        label: const Text('生成六个选项')),
                  if (parsed.choices.isNotEmpty) ...<Widget>[
                    if (parsed.blocks.isNotEmpty)
                      SizedBox(
                          height: 12 +
                              (parsed.choices.length == 6 &&
                                      parsed.blocks.last.type ==
                                          MessageContentBlockType.markdown &&
                                      StoryMarkdownDocument
                                          .endsInSpokenParagraph(
                                              parsed.blocks.last.content)
                                  ? (theme.textTheme.bodyLarge?.fontSize ??
                                          16) *
                                      .5
                                  : 0)),
                    StoryChoicePanel(
                      key: ValueKey(widget.message.displayContent),
                      onRefresh: widget.onRefreshChoices,
                      choices: parsed.choices,
                      onChoicesSelected:
                          widget.isStreaming ? null : widget.onChoicesSelected,
                      onPreviewChoice:
                          widget.isStreaming ? null : widget.onPreviewChoice,
                      onResetChoices:
                          widget.isStreaming ? null : widget.onResetChoices,
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (widget.reading?.novel != true ||
                      showActions ||
                      _showSelection)
                    _FooterRow(
                      timestamp: _footerTimestamp,
                      tokenEstimate: widget.message.tokenEstimate,
                      timestampColor: AppTheme.textWeak,
                      showSelection: _showSelection,
                      selectionValue: _selectionValue,
                      onToggleSelection: _selectionHandler,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildAssistantBlocks(
    BuildContext context,
    List<MessageContentBlock> blocks,
  ) {
    final widgets = <Widget>[];
    for (var index = 0; index < blocks.length; index++) {
      widgets.add(_buildAssistantBlock(context, blocks[index]));
      if (index != blocks.length - 1) {
        widgets.add(const SizedBox(height: 12));
      }
    }

    if (widgets.isEmpty) {
      widgets.add(
        _assistantPlaceholder(context),
      );
    }

    return widgets;
  }

  List<Widget> _buildAssistantSegments(
    BuildContext context,
    ParsedMessageContent parsed,
  ) {
    if (parsed.groupChatMessages.isNotEmpty) {
      return <Widget>[
        _GroupChatMessageFlow(
          onExcerpt: widget.onExcerpt,
          onQuote: widget.onQuote == null
              ? null
              : () => widget.onQuote!(_storySelectedText),
          onSelectedText: (text) => _storySelectedText = text,
          onRewrite: widget.onRewrite == null
              ? null
              : () => widget.onRewrite!(_storySelectedText),
          messages: parsed.groupChatMessages,
          npcProfiles: widget.npcProfiles,
          onMention: widget.isStreaming ? null : widget.onGroupChatMention,
          onReply: widget.isStreaming ? null : widget.onGroupChatReply,
        ),
        if (parsed.blocks.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          ..._buildAssistantBlocks(context, parsed.blocks),
        ],
      ];
    }

    if (parsed.segments.isEmpty) {
      return _buildAssistantBlocks(context, parsed.blocks);
    }

    final widgets = <Widget>[];
    for (var index = 0; index < parsed.segments.length; index++) {
      widgets.addAll(_buildAssistantBlocks(context, parsed.segments[index]));
      if (index != parsed.segments.length - 1) {
        widgets.add(const SizedBox(height: 14));
      }
    }
    return widgets;
  }

  Widget _buildAssistantBlock(BuildContext context, MessageContentBlock block) {
    switch (block.type) {
      case MessageContentBlockType.markdown:
        final textColor = AppTheme.assistantBubbleTextColor;
        final effectiveTextColor =
            widget.customBubbleStyle?.textFor(false) ?? textColor;
        return _assistantTextBubble(
          child: StorySelectionArea(
            onChanged: (value) => _storySelectedText = value,
            onExcerpt: widget.onExcerpt,
            onQuote: widget.onQuote == null
                ? null
                : () => widget.onQuote!(_storySelectedText),
            onRewrite: widget.onRewrite == null
                ? null
                : () => widget.onRewrite!(_storySelectedText),
            child: StoryMarkdown(
              data: block.content,
              spacing:
                  widget.reading?.novel == true ? widget.reading!.spacing : 12,
              isStreaming: widget.isStreaming,
              backgrounds: widget.reading?.novel == true
                  ? [AppTheme.panel]
                  : BubbleAppearance.assistantBackgrounds(
                      widget.equippedFrameId, widget.customBubbleStyle),
              style: widget.reading?.novel == true
                  ? TextStyle(
                      fontFamily: widget.reading!.family,
                      fontSize: widget.reading!.size,
                      height: widget.reading!.height,
                      color: AppTheme.textMain)
                  : Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: effectiveTextColor,
                        height: 1.62,
                      ),
            ),
          ),
        );
      case MessageContentBlockType.code:
        return _StandaloneCodeCard(
          title: block.language.trim().isEmpty ? 'code' : block.language,
          code: block.content,
        );
      case MessageContentBlockType.runnablePreview:
        final isTheater = block.content.contains('data-inline-theater') ||
            widget.message.inlineTheaterThemeId != null;
        if (isTheater &&
            InlineTheaterContract.validateDocument(block.content,
                    expectedTheme: widget.message.inlineTheaterThemeId)
                .isNotEmpty) {
          return widget.isStreaming
              ? const _PreviewPlaceholder()
              : const Text(InlineTheaterContract.unavailable);
        }
        if (widget.isStreaming && !isTheater) {
          return const _PreviewPlaceholder();
        }
        final screenWidth = MediaQuery.sizeOf(context).width;
        final isCompactViewport = screenWidth < 700;
        final assistantFlowWidth = min(screenWidth * 0.92, 860.0);
        final previewRightGutter = isCompactViewport ? 20.0 : 0.0;
        final previewWidth = isCompactViewport
            ? max(220.0, assistantFlowWidth - previewRightGutter - 28)
            : double.infinity;
        return Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.only(right: previewRightGutter),
            child: SizedBox(
              width: previewWidth,
              child: _StandalonePreviewCard(
                document: block.content,
                localOnly: isTheater,
                height:
                    MessageContentParser.estimatePreviewHeight(block.content),
                onAction:
                    widget.isStreaming ? null : widget.onHtmlActionSelected,
                initiallyExpanded: !widget.deferHtmlPreview,
              ),
            ),
          ),
        );
    }
  }

  Widget _buildActionBar({required bool isUser}) {
    if (MediaQuery.sizeOf(context).width < 600) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        if (widget.onQuote != null)
          IconButton(
              tooltip: '接这句',
              onPressed: () => widget.onQuote!(_storySelectedText),
              icon: const Icon(Icons.format_quote)),
        IconButton(
            tooltip: isUser ? '消息操作' : '回复操作',
            onPressed: () => _openActionSheet(isUser),
            icon: const Icon(Icons.more_horiz)),
      ]);
    }
    final lightPalette = AppTheme.isLightPaletteMode;
    final iconColor = lightPalette ? AppTheme.textMain : Colors.white;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: lightPalette
            ? Colors.white.withValues(alpha: 0.74)
            : Colors.black.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: lightPalette
              ? AppTheme.activeLine.withValues(alpha: 0.72)
              : Colors.white.withValues(alpha: isUser ? 0.2 : 0.12),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _ActionIcon(
              tooltip: AppTheme.glitchText('复制'),
              icon: Icons.content_copy_outlined,
              onTap: widget.onCopy,
              color: iconColor,
            ),
            if (widget.onQuote != null)
              _ActionIcon(
                  tooltip: '接这句',
                  icon: Icons.format_quote,
                  onTap: () => widget.onQuote!(_storySelectedText),
                  color: iconColor),
            if (!isUser && widget.onRewrite != null)
              _ActionIcon(
                  tooltip: '局部重写 / 版本',
                  icon: Icons.auto_fix_high,
                  onTap: () => widget.onRewrite!(_storySelectedText),
                  color: iconColor),
            if (widget.onRememberFact != null)
              _ActionIcon(
                  tooltip: '记为重要事实',
                  icon: Icons.push_pin_outlined,
                  onTap: widget.onRememberFact,
                  color: iconColor),
            _ActionIcon(
              tooltip: AppTheme.glitchText('编辑'),
              icon: Icons.edit_outlined,
              onTap: widget.onEdit,
              color: iconColor,
            ),
            _ActionIcon(
              tooltip: AppTheme.glitchText('创建分支'),
              icon: Icons.call_split_rounded,
              onTap: widget.onCreateBranch,
              color: iconColor,
            ),
            _ActionIcon(
              tooltip: AppTheme.glitchText(
                widget.message.isBookmarked ? '编辑书签' : '加入书签',
              ),
              icon: widget.message.isBookmarked
                  ? Icons.bookmark_added_rounded
                  : Icons.bookmark_add_outlined,
              onTap: widget.onToggleBookmark,
              color: iconColor,
            ),
            if (!isUser)
              _ActionIcon(
                tooltip: AppTheme.glitchText('重新回复'),
                icon: Icons.refresh_rounded,
                onTap: widget.onRegenerate,
                color: iconColor,
              ),
            if (!isUser)
              _ActionIcon(
                tooltip: AppTheme.glitchText('美化成面板'),
                icon: Icons.auto_awesome_rounded,
                onTap: widget.onBeautifyPanel,
                color: iconColor,
              ),
            if (!isUser)
              _ActionIcon(
                tooltip: AppTheme.glitchText('格式说明'),
                icon: Icons.code_rounded,
                onTap: widget.onRepairFormat,
                color: iconColor,
              ),
            _ActionIcon(
              tooltip: AppTheme.glitchText('删除'),
              icon: Icons.delete_outline_rounded,
              onTap: widget.onDelete,
              color: iconColor,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openActionSheet(bool isUser) async {
    if (_shouldHideActions || _showSelection) {
      return;
    }

    final actions = <_MessageAction>[
      if (widget.onQuote != null)
        _MessageAction(
            label: '接这句',
            icon: Icons.format_quote,
            onTap: () => widget.onQuote!(_storySelectedText)),
      if (!isUser && widget.onRewrite != null)
        _MessageAction(
            label: '局部重写 / 版本',
            icon: Icons.auto_fix_high,
            onTap: () => widget.onRewrite!(_storySelectedText)),
      if (widget.onRememberFact != null)
        _MessageAction(
            label: '记为重要事实',
            icon: Icons.push_pin_outlined,
            onTap: widget.onRememberFact),
      _MessageAction(
        label: '复制消息',
        icon: Icons.content_copy_outlined,
        onTap: widget.onCopy,
      ),
      _MessageAction(
        label: '编辑内容',
        icon: Icons.edit_outlined,
        onTap: widget.onEdit,
      ),
      _MessageAction(
        label: '创建剧情分支',
        icon: Icons.call_split_rounded,
        onTap: widget.onCreateBranch,
      ),
      _MessageAction(
        label: widget.message.isBookmarked ? '编辑书签' : '加入书签',
        icon: widget.message.isBookmarked
            ? Icons.bookmark_added_rounded
            : Icons.bookmark_add_outlined,
        onTap: widget.onToggleBookmark,
      ),
      if (!isUser)
        _MessageAction(
          label: '重新回复',
          icon: Icons.refresh_rounded,
          onTap: widget.onRegenerate,
        ),
      if (!isUser)
        _MessageAction(
          label: '美化成互动面板',
          icon: Icons.auto_awesome_rounded,
          onTap: widget.onBeautifyPanel,
        ),
      if (!isUser)
        _MessageAction(
          label: '格式代码说明',
          icon: Icons.code_rounded,
          onTap: widget.onRepairFormat,
        ),
      _MessageAction(
        label: '多选',
        icon: Icons.done_all_rounded,
        onTap: widget.onSelectMultiple,
      ),
      _MessageAction(
        label: '删除消息',
        icon: Icons.delete_outline_rounded,
        onTap: widget.onDelete,
        destructive: true,
      ),
    ].where((action) => action.onTap != null).toList(growable: false);

    if (actions.isEmpty) {
      return;
    }

    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.52),
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        final lightPalette = AppTheme.isLightPaletteMode;
        final dialogTextColor = lightPalette ? AppTheme.textMain : Colors.white;
        final closeColor = lightPalette
            ? AppTheme.textMuted
            : Colors.white.withValues(alpha: 0.78);
        final dialogWidth =
            min(MediaQuery.sizeOf(dialogContext).width - 32, 420.0);
        return Dialog(
          elevation: 0,
          backgroundColor: Colors.transparent,
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: dialogWidth,
                maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.78,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      AppTheme.activePalette.panelStart.withValues(alpha: 0.98),
                      AppTheme.activePalette.panelEnd.withValues(alpha: 0.96),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: AppTheme.activeSoft.withValues(alpha: 0.30),
                  ),
                  boxShadow: AppTheme.neonGlow(alpha: 0.22),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                AppTheme.glitchText(isUser ? '消息操作' : '回复操作'),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: dialogTextColor,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: AppTheme.glitchText('关闭'),
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(),
                              icon: const Icon(Icons.close_rounded),
                              color: closeColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (final action in actions) ...<Widget>[
                          ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            leading: Icon(
                              action.icon,
                              color: action.destructive
                                  ? AppTheme.activeSoft
                                  : dialogTextColor,
                            ),
                            title: Text(
                              AppTheme.glitchText(action.label),
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: action.destructive
                                    ? AppTheme.activeSoft
                                    : dialogTextColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onTap: () {
                              Navigator.of(dialogContext).pop();
                              action.onTap?.call();
                            },
                          ),
                          const SizedBox(height: 4),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String get _sanitizedAssistantContent {
    if (!widget.isStreaming) {
      return MessageContentParser.normalizeChoiceBlocks(
          widget.message.displayContent);
    }

    if (!widget.streamingTextEnabled) {
      return '';
    }

    final text = MessageContentParser.visibleStreamingText(
      widget.message.displayContent,
    );
    final docs = NarrativeContent.htmlDocuments(widget.message.content);
    final ready = docs.length == 1 &&
        InlineTheaterContract.validateDocument(docs.single,
                expectedTheme: widget.message.inlineTheaterThemeId)
            .isEmpty;
    return ready ? '$text\n\n```html\n${docs.single}\n```' : text;
  }

  String get _footerTimestamp {
    if (widget.isStreaming) {
      return AppTheme.glitchText('生成中 ${widget.streamingElapsedSeconds}s');
    }
    return _formatTimestamp(widget.message.timestamp);
  }

  String _formatTimestamp(DateTime value) {
    final local = value.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$month-$day $hour:$minute';
  }
}

class _BookmarkNotePill extends StatelessWidget {
  const _BookmarkNotePill({
    required this.note,
    required this.color,
  });

  final String note;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.activeAccent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.activeAccent.withValues(alpha: 0.32),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.bookmark_added_rounded,
            size: 16,
            color: color.withValues(alpha: 0.86),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              AppTheme.glitchText(note),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: color.withValues(alpha: 0.88),
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StandaloneCodeCard extends StatelessWidget {
  const _StandaloneCodeCard({
    required this.title,
    required this.code,
  });

  final String title;
  final String code;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.28),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            SelectableText(
              code,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontFamily: 'monospace',
                height: 1.55,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StandalonePreviewCard extends StatefulWidget {
  const _StandalonePreviewCard({
    required this.document,
    required this.height,
    this.onAction,
    this.localOnly = false,
    this.initiallyExpanded = true,
  });

  final bool localOnly;
  final String document;
  final double height;
  final ValueChanged<String>? onAction;
  final bool initiallyExpanded;

  @override
  State<_StandalonePreviewCard> createState() => _StandalonePreviewCardState();
}

class _StandalonePreviewCardState extends State<_StandalonePreviewCard> {
  int _previewVersion = 0;
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  void didUpdateWidget(covariant _StandalonePreviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document != widget.document) {
      _previewVersion = 0;
      _expanded = widget.initiallyExpanded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.panel.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.16),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          _PreviewToolbar(
            label: widget.localOnly ? '番外 · 不影响主线' : '互动剧情面板',
            onFullscreen: _openFullscreen,
            onToggle: () => setState(() => _expanded = !_expanded),
            expanded: _expanded,
            onReset:
                _expanded ? () => setState(() => _previewVersion += 1) : null,
            onCopy: _copySource,
            onExport: _exportSource,
          ),
          if (_expanded) ...<Widget>[
            const SizedBox(height: 8),
            RunnableCodePreview(
              key: ValueKey<int>(_previewVersion),
              document: widget.document,
              height: widget.height,
              onAction: widget.localOnly ? null : widget.onAction,
              interactionPolicy: widget.localOnly
                  ? HtmlInteractionPolicy.localOnly
                  : HtmlInteractionPolicy.actions,
            ),
          ] else ...<Widget>[
            const SizedBox(height: 8),
            _DeferredPreviewHint(
              localOnly: widget.localOnly,
              documentLength: widget.document.length,
              onExpand: () => setState(() => _expanded = true),
              onFullscreen: _openFullscreen,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _copySource() async {
    await Clipboard.setData(ClipboardData(text: widget.document));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('HTML 源码已复制')),
    );
  }

  Future<void> _exportSource() async {
    final ok = await downloadTextFile(
      filename: 'interactive_panel.html',
      content: RunnableHtmlSandbox.build(
          document: widget.document,
          trustedBridgeScript: HtmlInteractionBridge.build(
              policy: HtmlInteractionPolicy.localOnly)),
      mimeType: 'text/html;charset=utf-8',
    );
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? 'HTML 面板已导出' : '当前平台暂不支持导出')),
    );
  }

  Future<void> _openFullscreen() async {
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        backgroundColor: AppTheme.panel,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        widget.localOnly ? '番外 · 不影响主线' : '互动剧情面板',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: RunnableCodePreview(
                        document: widget.document,
                        height: MediaQuery.sizeOf(context).height * 0.82,
                        onAction: widget.localOnly ? null : widget.onAction,
                        interactionPolicy: widget.localOnly
                            ? HtmlInteractionPolicy.localOnly
                            : HtmlInteractionPolicy.actions,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewToolbar extends StatelessWidget {
  const _PreviewToolbar({
    required this.label,
    required this.onFullscreen,
    required this.onToggle,
    required this.expanded,
    required this.onReset,
    required this.onCopy,
    required this.onExport,
  });

  final String label;
  final VoidCallback onFullscreen;
  final VoidCallback onToggle;
  final bool expanded;
  final VoidCallback? onReset;
  final VoidCallback onCopy;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppTheme.activePrimary,
                  fontWeight: FontWeight.w900,
                ),
          ),
        ),
        _PreviewToolButton(
          tooltip: expanded ? '折叠预览' : '展开预览',
          icon:
              expanded ? Icons.unfold_less_rounded : Icons.unfold_more_rounded,
          onTap: onToggle,
        ),
        _PreviewToolButton(
          tooltip: '全屏',
          icon: Icons.open_in_full_rounded,
          onTap: onFullscreen,
        ),
        _PreviewToolButton(
          tooltip: '重置交互',
          icon: Icons.restart_alt_rounded,
          onTap: onReset,
        ),
        _PreviewToolButton(
          tooltip: '复制源码',
          icon: Icons.content_copy_outlined,
          onTap: onCopy,
        ),
        _PreviewToolButton(
          tooltip: '导出 HTML',
          icon: Icons.download_rounded,
          onTap: onExport,
        ),
      ],
    );
  }
}

class _PreviewToolButton extends StatelessWidget {
  const _PreviewToolButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: IconButton(
        visualDensity: VisualDensity.compact,
        onPressed: onTap,
        icon: Icon(icon, size: 18),
      ),
    );
  }
}

class _GroupChatMessageFlow extends StatelessWidget {
  const _GroupChatMessageFlow({
    required this.messages,
    required this.npcProfiles,
    this.onExcerpt,
    this.onMention,
    this.onReply,
    this.onSelectedText,
    this.onQuote,
    this.onRewrite,
  });

  final ValueChanged<String>? onExcerpt;
  final List<GroupChatMessage> messages;
  final List<NpcProfile> npcProfiles;
  final ValueChanged<GroupChatMessage>? onMention;
  final ValueChanged<GroupChatMessage>? onReply;
  final ValueChanged<String?>? onSelectedText;
  final VoidCallback? onQuote;
  final VoidCallback? onRewrite;

  @override
  Widget build(BuildContext context) {
    final messagesById = <String, GroupChatMessage>{
      for (final message in messages)
        if (message.id.trim().isNotEmpty) message.id.trim(): message,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var index = 0; index < messages.length; index++) ...<Widget>[
          _GroupChatBubble(
            message: messages[index],
            npcProfile: _resolveNpcProfile(messages[index]),
            replyTarget: messagesById[messages[index].replyTo.trim()],
            onMention: onMention,
            onReply: onReply,
            onSelectedText: onSelectedText,
            onExcerpt: onExcerpt,
            onQuote: onQuote,
            onRewrite: onRewrite,
          ),
          if (index != messages.length - 1) const SizedBox(height: 9),
        ],
      ],
    );
  }

  NpcProfile? _resolveNpcProfile(GroupChatMessage message) {
    final speakerId = message.speakerId.trim();
    if (speakerId.isNotEmpty && speakerId != 'narrator') {
      for (final profile in npcProfiles) {
        if (profile.id.trim() == speakerId) {
          return profile;
        }
      }
    }

    final speakerName = _normalizeSpeakerName(message.speaker);
    if (speakerName.isEmpty) {
      return null;
    }
    for (final profile in npcProfiles) {
      if (_normalizeSpeakerName(profile.name) == speakerName) {
        return profile;
      }
    }
    return null;
  }

  String _normalizeSpeakerName(String value) =>
      value.trim().replaceAll(RegExp(r'\s+'), '').toLowerCase();
}

class _GroupChatBubble extends StatelessWidget {
  const _GroupChatBubble({
    required this.message,
    required this.npcProfile,
    this.onExcerpt,
    required this.replyTarget,
    this.onMention,
    this.onReply,
    this.onSelectedText,
    this.onQuote,
    this.onRewrite,
  });

  final ValueChanged<String>? onExcerpt;
  final GroupChatMessage message;
  final NpcProfile? npcProfile;
  final GroupChatMessage? replyTarget;
  final ValueChanged<GroupChatMessage>? onMention;
  final ValueChanged<GroupChatMessage>? onReply;
  final ValueChanged<String?>? onSelectedText;
  final VoidCallback? onQuote;
  final VoidCallback? onRewrite;

  static const List<Color> _speakerPalette = <Color>[
    Color(0xFF287D8E),
    Color(0xFF9A4E68),
    Color(0xFF8A6A19),
    Color(0xFF4F68A5),
    Color(0xFF3E7E5B),
    Color(0xFF9A583B),
    Color(0xFF7A5798),
  ];

  @override
  Widget build(BuildContext context) {
    final narration = message.isNarration;
    final theme = Theme.of(context);
    final vinyl = AppTheme.isVinylMode;
    final speakerColor = narration
        ? AppTheme.activePrimary
        : _speakerColor(message.speakerId.trim().isNotEmpty
            ? message.speakerId
            : message.speaker);
    final color = vinyl
        ? (narration ? const Color(0xFFF0C06B) : const Color(0xFFFFD58C))
        : speakerColor;
    final fill = vinyl
        ? (narration
            ? const Color(0xFF2A160C).withValues(alpha: 0.88)
            : const Color(0xFF392012).withValues(alpha: 0.92))
        : narration
            ? AppTheme.activePrimary.withValues(alpha: 0.075)
            : speakerColor.withValues(alpha: 0.085);
    final border = vinyl
        ? (narration
            ? const Color(0xFFE0A950).withValues(alpha: 0.82)
            : const Color(0xFFFFC978).withValues(alpha: 0.88))
        : narration
            ? AppTheme.activeLine.withValues(alpha: 0.75)
            : speakerColor.withValues(alpha: 0.42);
    final textColor =
        vinyl ? const Color(0xFFFFE7BE) : AppTheme.assistantBubbleTextColor;
    final radius = AppTheme.isTerminalMode
        ? 8.0
        : AppTheme.isEldritchMode
            ? 10.0
            : 18.0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _buildAvatar(narration: narration, color: color),
        const SizedBox(width: 9),
        Flexible(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: min(MediaQuery.sizeOf(context).width * 0.76, 680.0),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: border),
                boxShadow: vinyl
                    ? <BoxShadow>[
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.30),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ]
                    : null,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(13, 8, 8, 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            message.speaker,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: color,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        if (!narration && onMention != null)
                          _GroupChatActionButton(
                            icon: Icons.alternate_email_rounded,
                            tooltip: '@${message.speaker}',
                            onPressed: () => onMention!(message),
                          ),
                        if (onReply != null)
                          _GroupChatActionButton(
                            icon: Icons.reply_rounded,
                            tooltip: '回复这条消息',
                            onPressed: () => onReply!(message),
                          ),
                      ],
                    ),
                    if (replyTarget != null) ...<Widget>[
                      const SizedBox(height: 5),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(9, 6, 9, 7),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(6),
                          border: Border(
                            left: BorderSide(color: color, width: 2),
                          ),
                        ),
                        child: Text(
                          '${replyTarget!.speaker}：${_clipReply(replyTarget!.content)}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: textColor.withValues(alpha: 0.78),
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    StorySelectionArea(
                      onChanged: onSelectedText,
                      onExcerpt: onExcerpt,
                      onQuote: onQuote,
                      onRewrite: onRewrite,
                      child: StoryMarkdown(
                        data: message.content,
                        backgrounds: [fill],
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: textColor,
                          height: narration ? 1.62 : 1.5,
                          fontWeight:
                              narration ? FontWeight.w500 : FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAvatar({required bool narration, required Color color}) {
    if (!narration) {
      return CharacterAvatar(
        name: message.speaker,
        avatarDataUri: npcProfile?.avatarDataUri ?? '',
        size: 38,
      );
    }
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        shape: BoxShape.circle,
        border: Border.all(color: color.withValues(alpha: 0.42)),
      ),
      child: Icon(Icons.auto_stories_outlined, size: 19, color: color),
    );
  }

  Color _speakerColor(String key) {
    var hash = 0;
    for (final codeUnit in key.codeUnits) {
      hash = ((hash * 31) + codeUnit) & 0x7fffffff;
    }
    return _speakerPalette[hash % _speakerPalette.length];
  }

  String _clipReply(String value) {
    final compact = value.trim().replaceAll(RegExp(r'\s+'), ' ');
    return compact.length <= 64 ? compact : '${compact.substring(0, 64)}...';
  }
}

class _GroupChatActionButton extends StatelessWidget {
  const _GroupChatActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 30,
        height: 30,
        child: IconButton(
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          onPressed: onPressed,
          icon: Icon(icon, size: 17),
        ),
      ),
    );
  }
}

class _DeferredPreviewHint extends StatelessWidget {
  const _DeferredPreviewHint({
    this.localOnly = false,
    required this.documentLength,
    required this.onExpand,
    required this.onFullscreen,
  });

  final bool localOnly;
  final int documentLength;
  final VoidCallback onExpand;
  final VoidCallback onFullscreen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.activePrimary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppTheme.activeLine.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            AppTheme.glitchText(localOnly ? '番外已折叠' : 'HTML 美化框已折叠'),
            style: theme.textTheme.labelLarge?.copyWith(
              color: AppTheme.textMain,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            AppTheme.glitchText(
              localOnly
                  ? '展开看看这一回合的小彩蛋。'
                  : '这段面板约 ${_formatPreviewSize(documentLength)}，展开时才会渲染，长聊天会更顺。',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppTheme.textMuted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              FilledButton.tonalIcon(
                onPressed: onExpand,
                icon: const Icon(Icons.unfold_more_rounded, size: 18),
                label: Text(AppTheme.glitchText('展开')),
              ),
              OutlinedButton.icon(
                onPressed: onFullscreen,
                icon: const Icon(Icons.open_in_full_rounded, size: 18),
                label: Text(AppTheme.glitchText('全屏查看')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _formatPreviewSize(int chars) {
    if (chars >= 1000000) {
      return '${(chars / 1000000).toStringAsFixed(1)}M 字符';
    }
    if (chars >= 1000) {
      return '${(chars / 1000).toStringAsFixed(1)}K 字符';
    }
    return '$chars 字符';
  }
}

class _PreviewPlaceholder extends StatelessWidget {
  const _PreviewPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '预览会在回复生成完成后自动显示。',
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
}

class _FooterRow extends StatelessWidget {
  const _FooterRow({
    required this.timestamp,
    required this.tokenEstimate,
    required this.timestampColor,
    required this.showSelection,
    required this.selectionValue,
    required this.onToggleSelection,
  });

  final String timestamp;
  final int? tokenEstimate;
  final Color timestampColor;
  final bool showSelection;
  final bool selectionValue;
  final ValueChanged<bool>? onToggleSelection;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            tokenEstimate == null
                ? timestamp
                : '$timestamp · ${_formatTokenEstimate(tokenEstimate!)} tokens',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: timestampColor,
                ),
          ),
        ),
        if (showSelection)
          Checkbox(
            value: selectionValue,
            onChanged: (value) {
              if (value == null || onToggleSelection == null) {
                return;
              }
              onToggleSelection!(value);
            },
          ),
      ],
    );
  }

  String _formatTokenEstimate(int value) {
    if (value >= 10000) {
      return '${(value / 1000).toStringAsFixed(1)}k';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(value >= 10000 ? 0 : 1)}k';
    }
    return value.toString();
  }
}

class _MessageAction {
  const _MessageAction({
    required this.label,
    required this.icon,
    this.onTap,
    this.destructive = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool destructive;
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    required this.color,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: IconButton(
        visualDensity: VisualDensity.compact,
        onPressed: onTap,
        icon: Icon(icon, size: 18, color: color, semanticLabel: tooltip),
      ),
    );
  }
}
