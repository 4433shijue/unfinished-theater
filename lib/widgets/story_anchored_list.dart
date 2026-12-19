import 'dart:async';
import 'package:flutter/material.dart';

/// Marks a rendered paragraph without introducing a layout or storage key.
class StoryReadingParagraph extends StatelessWidget {
  const StoryReadingParagraph(
      {super.key, required this.text, required this.child});
  final String text;
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

/// Lazy chat list with measured message anchors, shared by main and NPC chats.
class StoryAnchoredList extends StatefulWidget {
  const StoryAnchoredList(
      {super.key,
      required this.controller,
      required this.ids,
      required this.itemBuilder,
      required this.separatorBuilder,
      required this.onPosition,
      this.savedPosition = const {},
      this.padding = EdgeInsets.zero,
      this.scopeKey = '',
      this.readingActive,
      this.generating = false});
  final bool? readingActive;
  final ScrollController controller;
  // A List.map view keeps length and elementAt cheap without copying the
  // entire conversation on each streamed update.
  final Iterable<String> ids;
  final IndexedWidgetBuilder itemBuilder;
  final IndexedWidgetBuilder separatorBuilder;
  final void Function(String id, double fraction, bool leaving) onPosition;
  final Map<String, dynamic> savedPosition;
  final EdgeInsets padding;
  final bool generating;
  final String scopeKey;
  @override
  State<StoryAnchoredList> createState() => StoryAnchoredListState();
}

class StoryAnchoredListState extends State<StoryAnchoredList>
    with WidgetsBindingObserver {
  final _keys = <String, ({GlobalKey key, int index})>{};
  int _scope = 0;
  int _origin = 0;
  static const _center = ValueKey('reading-origin');
  static const longHistory = 64;

  // Leave enough rows after the origin to fill the viewport at the end.
  int _originFor(int index) => widget.ids.length < longHistory
      ? 0
      : index.clamp(0, widget.ids.length - 16);
  bool _captureScheduled = false;

  GlobalKey _keyFor(int index) {
    final id = widget.ids.elementAt(index);
    final key = _keys[id]?.key ?? GlobalKey();
    _keys[id] = (key: key, index: index);
    return key;
  }

  int _indexOf(String id) {
    final hint = _keys[id]?.index;
    if (hint != null &&
        hint < widget.ids.length &&
        widget.ids.elementAt(hint) == id) {
      return hint;
    }
    var i = 0;
    for (final value in widget.ids) {
      if (id == value) return i;
      i++;
    }
    return -1;
  }

  Timer? _saveTimer;
  Timer? _cueTimer;
  ({String id, String text, double y})? _returnPoint;
  Rect? _cue;
  int _visit = 0;
  bool _following = true;
  bool _jumping = false;
  bool _newContent = false;
  bool _restored = false;
  String? _anchorId;
  double _anchorFraction = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_onScroll);
    _restoreScope();
  }

  void _restoreScope() {
    final scope = ++_scope;
    _jumping = false;
    _keys.clear();
    _anchorId = widget.savedPosition['messageId']?.toString();
    _origin = _originFor(
        _anchorId == null ? widget.ids.length - 1 : _indexOf(_anchorId!));
    final saved = widget.savedPosition['fraction'];
    _anchorFraction =
        saved is num && saved.isFinite ? saved.clamp(0, 1).toDouble() : 0;
    _restored = false;
    _newContent = false;
    _following = _anchorId == null;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || scope != _scope) return;
      if (_anchorId != null) {
        await jumpToMessage(_anchorId!, fraction: _anchorFraction);
      } else {
        await goToLatest();
      }
      if (mounted && scope == _scope) _restored = true;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _save(true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_restored && !_following && _anchorId != null) {
      final scope = _scope;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && scope == _scope && _anchorId != null) {
          jumpToMessage(_anchorId!, fraction: _anchorFraction);
        }
      });
    }
  }

  @override
  void didUpdateWidget(StoryAnchoredList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onScroll);
      widget.controller.addListener(_onScroll);
    }
    if (oldWidget.scopeKey != widget.scopeKey) {
      _visit++;
      _returnPoint = null;
      _cue = null;
      _cueTimer?.cancel();
    } else if (oldWidget.readingActive != widget.readingActive) {
      final visit = ++_visit;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || visit != _visit) return;
        if (widget.readingActive == false) {
          _rememberParagraph();
        } else if (widget.readingActive == true) {
          _restoreParagraph(visit);
        }
      });
    }
    if (oldWidget.scopeKey != widget.scopeKey) {
      _saveTimer?.cancel();
      if (_anchorId != null) {
        oldWidget.onPosition(_anchorId!, _anchorFraction, true);
      }
      _restoreScope();
      return;
    }
    final scope = _scope;
    if (_origin >= widget.ids.length) {
      _origin = _originFor(widget.ids.length - 1);
    }
    if (_anchorId != null &&
        _indexOf(_anchorId!) < 0 &&
        widget.ids.isNotEmpty) {
      final oldIndex = oldWidget.ids.takeWhile((id) => id != _anchorId).length;
      final nearest =
          widget.ids.elementAt(oldIndex.clamp(0, widget.ids.length - 1));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && scope == _scope) jumpToMessage(nearest);
      });
    }
    if (widget.readingActive != false &&
        (oldWidget.ids.length != widget.ids.length || widget.generating)) {
      if (_following) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && scope == _scope && _following && !_jumping) {
            goToLatest();
          }
        });
      } else if (widget.ids.length > oldWidget.ids.length ||
          widget.generating) {
        _newContent = true;
      }
    }
  }

  @override
  void dispose() {
    _cueTimer?.cancel();
    _saveTimer?.cancel();
    _save(true);
    widget.controller.removeListener(_onScroll);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  List<({String id, int index, double top, double height})> _visible() {
    final viewport = context.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize) return [];
    final origin = viewport.localToGlobal(Offset.zero).dy;
    final result = <({String id, int index, double top, double height})>[];
    _keys.removeWhere((_, item) => item.key.currentContext == null);
    for (final entry in _keys.entries) {
      final box = entry.value.key.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize || !box.attached) continue;
      final top = box.localToGlobal(Offset.zero).dy - origin;
      if (top + box.size.height > 0 && top < viewport.size.height) {
        result.add((
          id: entry.key,
          index: entry.value.index,
          top: top,
          height: box.size.height
        ));
      }
    }
    result.sort((a, b) => a.index.compareTo(b.index));
    return result;
  }

  void _onScroll() {
    if (_cue != null) _clearCue();
    if (_jumping || !_restored || !widget.controller.hasClients) return;
    final atEnd = widget.controller.position.extentAfter < 80;
    if (atEnd != _following || (_newContent && atEnd)) {
      setState(() {
        _following = atEnd;
        if (atEnd) _newContent = false;
      });
    }
    // Scroll notifications precede lazy-list layout. Sample after that frame,
    // otherwise a large jump may persist a recycled item from the old viewport.
    if (!_captureScheduled) {
      _captureScheduled = true;
      final scope = _scope;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _captureScheduled = false;
        if (mounted && scope == _scope && !_jumping && _restored) {
          _capturePosition();
        }
      });
    }
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted || _jumping) return;
      _capturePosition();
      _save(false);
    });
  }

  List<({String id, String text, Rect rect})> _paragraphs({String? only}) {
    final viewport = context.findRenderObject() as RenderBox;
    final result = <({String id, String text, Rect rect})>[];
    for (final entry in _keys.entries) {
      if (only != null && entry.key != only) continue;
      final item = entry.value.key.currentContext;
      if (item == null) continue;
      void visit(Element e) {
        final w = e.widget;
        if (w is StoryReadingParagraph) {
          final box = e.findRenderObject();
          if (box is RenderBox && box.attached && box.hasSize) {
            final xy = box.localToGlobal(Offset.zero, ancestor: viewport);
            result.add((id: entry.key, text: w.text, rect: xy & box.size));
          }
        } else {
          e.visitChildren(visit);
        }
      }

      item.visitChildElements(visit);
    }
    return result;
  }

  void _rememberParagraph() {
    _returnPoint = null;
    final all = _paragraphs();
    final height = (context.findRenderObject() as RenderBox).size.height;
    final p =
        all.where((p) => p.rect.bottom > 0 && p.rect.top < height).firstOrNull;
    if (p != null &&
        all.where((x) => x.id == p.id && x.text == p.text).length == 1) {
      _returnPoint = (id: p.id, text: p.text, y: p.rect.top);
    }
  }

  Future<void> _restoreParagraph(int visit) async {
    final point = _returnPoint;
    _returnPoint = null;
    if (point == null ||
        _indexOf(point.id) < 0 ||
        !widget.controller.hasClients) {
      return;
    }
    if (_keys[point.id]?.key.currentContext == null) {
      await jumpToMessage(point.id);
    }
    if (!mounted || _visit != visit) return;
    final matches =
        _paragraphs(only: point.id).where((p) => p.text == point.text).toList();
    if (matches.length != 1) return;
    final r = matches.single.rect, pos = widget.controller.position;
    final offset = (pos.pixels + r.top - point.y)
        .clamp(pos.minScrollExtent, pos.maxScrollExtent);
    final dy = offset - pos.pixels;
    if (dy.abs() > 1) widget.controller.jumpTo(offset);
    final y = (r.top - dy)
        .clamp(0.0, (context.findRenderObject() as RenderBox).size.height);
    if (r.bottom - dy <= y) return;
    setState(() => _cue = Rect.fromLTWH(
        (r.left - 5).clamp(0.0, double.infinity),
        y,
        2,
        (r.bottom - dy - y).clamp(0.0, 36.0)));
    _cueTimer?.cancel();
    _cueTimer = Timer(const Duration(milliseconds: 1600), _clearCue);
  }

  void _clearCue() {
    if (mounted && _cue != null) setState(() => _cue = null);
  }

  void _capturePosition() {
    final visible = _visible();
    if (visible.isNotEmpty) {
      _anchorId = visible.first.id;
      _anchorFraction =
          (-visible.first.top / visible.first.height).clamp(0.0, 1.0);
    }
  }

  void _save(bool leaving) {
    if (_anchorId != null) {
      widget.onPosition(_anchorId!, _anchorFraction, leaving);
    }
  }

  Future<void> goToLatest() async {
    if (!mounted || !widget.controller.hasClients) return;
    if (_jumping) return;
    final scope = _scope;
    _saveTimer?.cancel();
    _jumping = true;
    try {
      if (widget.ids.length >= longHistory &&
          _origin != _originFor(widget.ids.length - 1) &&
          _keys[widget.ids.last]?.key.currentContext == null) {
        await _moveOrigin(widget.ids.length - 1);
        if (!mounted || scope != _scope) return;
      }
      for (var i = 0; i < 16 && mounted && widget.controller.hasClients; i++) {
        widget.controller.jumpTo(widget.controller.position.maxScrollExtent);
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted || scope != _scope || !widget.controller.hasClients) {
          return;
        }
        if (widget.controller.position.extentAfter < 1) break;
      }
    } finally {
      if (scope == _scope) _jumping = false;
    }
    if (!mounted || scope != _scope) return;
    final rebuild = _newContent;
    _following = true;
    _newContent = false;
    if (widget.ids.isNotEmpty) {
      _anchorId = widget.ids.last;
      _anchorFraction = 0;
    }
    if (rebuild) setState(() {});
  }

  // Centering lets the two lazy slivers grow out from the requested row.
  // A pixel jump through thousands of variable-height rows lays them all out.
  Future<void> _moveOrigin(int index) async {
    setState(() => _origin = _originFor(index));
    widget.controller.jumpTo(0);
    await WidgetsBinding.instance.endOfFrame;
  }

  Future<void> jumpToMessage(String id, {double fraction = 0}) async {
    if (_jumping || widget.ids.isEmpty || !widget.controller.hasClients) return;
    final scope = _scope;
    var index = _indexOf(id);
    if (index < 0) {
      final neighbors = [
        widget.savedPosition['nextId'],
        widget.savedPosition['previousId']
      ];
      index = neighbors
              .map((n) => _indexOf(n?.toString() ?? ''))
              .where((i) => i >= 0)
              .firstOrNull ??
          (int.tryParse('${widget.savedPosition['index']}') ??
                  widget.ids.length - 1)
              .clamp(0, widget.ids.length - 1);
      id = widget.ids.elementAt(index);
      fraction = 0;
    }
    _saveTimer?.cancel();
    _jumping = true;
    _following = false;
    try {
      if (_keys[id]?.key.currentContext == null &&
          widget.ids.length >= longHistory) {
        await _moveOrigin(index);
        if (!mounted || scope != _scope || !widget.controller.hasClients) {
          return;
        }
      }
      double low = widget.controller.position.minScrollExtent,
          high = widget.controller.position.maxScrollExtent;
      for (var attempt = 0;
          attempt < 60 &&
              mounted &&
              scope == _scope &&
              widget.controller.hasClients;
          attempt++) {
        final itemContext = _keys[id]?.key.currentContext;
        if (itemContext != null && itemContext.mounted) {
          await Scrollable.ensureVisible(itemContext,
              alignment: 0, duration: Duration.zero);
          await WidgetsBinding.instance.endOfFrame;
          if (!mounted || scope != _scope || !widget.controller.hasClients) {
            break;
          }
          final box = _keys[id]?.key.currentContext?.findRenderObject();
          if (box is RenderBox && box.hasSize) {
            final viewport = context.findRenderObject() as RenderBox;
            final top = box.localToGlobal(Offset.zero).dy -
                viewport.localToGlobal(Offset.zero).dy;
            final offset =
                widget.controller.offset + top + fraction * box.size.height;
            widget.controller.jumpTo(offset.clamp(
                widget.controller.position.minScrollExtent,
                widget.controller.position.maxScrollExtent));
          }
          _anchorId = id;
          _anchorFraction = fraction;
          _save(false);
          break;
        }
        final visible = _visible();
        if (visible.isNotEmpty) {
          if (index < visible.first.index) {
            high = widget.controller.offset;
          } else if (index > visible.last.index) {
            low = widget.controller.offset;
          }
        }
        high = high.clamp(low, widget.controller.position.maxScrollExtent);
        var offset = (low + high) / 2;
        if ((offset - widget.controller.offset).abs() < 1) {
          offset = (widget.controller.offset +
                  (visible.isNotEmpty && index < visible.first.index ? -1 : 1) *
                      widget.controller.position.viewportDimension)
              .clamp(widget.controller.position.minScrollExtent,
                  widget.controller.position.maxScrollExtent);
          high = widget.controller.position.maxScrollExtent;
        }
        widget.controller.jumpTo(offset);
        await WidgetsBinding.instance.endOfFrame;
      }
    } finally {
      if (scope == _scope) _jumping = false;
    }
  }

  Widget _row(BuildContext context, int index) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KeyedSubtree(
                key: _keyFor(index), child: widget.itemBuilder(context, index)),
            if (index + 1 < widget.ids.length)
              widget.separatorBuilder(context, index),
          ]);

  @override
  Widget build(BuildContext context) => Stack(children: [
        CustomScrollView(
          controller: widget.controller,
          center: _center,
          slivers: [
            if (_origin > 0)
              SliverPadding(
                padding: widget.padding.copyWith(bottom: 0),
                sliver: SliverList.builder(
                  itemCount: _origin,
                  itemBuilder: (context, i) => _row(context, _origin - i - 1),
                ),
              ),
            SliverPadding(
              key: _center,
              padding: widget.padding
                  .copyWith(top: _origin == 0 ? widget.padding.top : 0),
              sliver: SliverList.builder(
                itemCount: widget.ids.length - _origin,
                itemBuilder: (context, i) => _row(context, _origin + i),
              ),
            ),
          ],
        ),
        if (_cue case final rect?)
          Positioned.fromRect(
              rect: rect,
              child: IgnorePointer(
                  child: ColoredBox(
                      key: const ValueKey('story-return-cue'),
                      color: Theme.of(context).colorScheme.primary))),
        if (_newContent)
          Positioned(
              bottom: 12,
              right: 12,
              child: FilledButton.tonalIcon(
                  onPressed: goToLatest,
                  icon: const Icon(Icons.arrow_downward),
                  label: const Text('有新内容'))),
      ]);
}
