import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../utils/platform_utils.dart' show isWindows;

/// Bump after switching page or sub-tab: the page now showing puts focus on
/// its first card, so Enter opens it straight away.
final tabSelectablePageChanged = ValueNotifier(0);

/// Windows keyboard: Tab / Shift+Tab hop between the cards on the page (and
/// nothing else), Enter/Space runs [onSelect]. The card's own buttons drop out
/// of the Tab order; mouse clicks on them still work. Elsewhere, or with a
/// null [onSelect], [child] is returned untouched.
class TabSelectable extends StatefulWidget {
  final VoidCallback? onSelect;
  final double radius;
  final Widget child;

  const TabSelectable({
    super.key,
    required this.onSelect,
    this.radius = AppRadius.medium,
    required this.child,
  });

  @override
  State<TabSelectable> createState() => _TabSelectableState();
}

class _StepIntent extends Intent {
  final int step;
  const _StepIntent(this.step);
}

class _TabSelectableState extends State<TabSelectable> {
  static final _mounted = <_TabSelectableState>{};
  static bool _pending = false;

  final _node = FocusNode(debugLabel: 'TabSelectable');
  bool _focused = false;

  /// Cards on the page in front, in reading order. Hidden shell pages exclude
  /// focus, and a pushed route covers the page below, so both drop out.
  static List<_TabSelectableState> _visible() {
    final list = [
      for (final c in _mounted)
        if (c.widget.onSelect != null &&
            c._node.context != null &&
            c._node.canRequestFocus &&
            (ModalRoute.of(c.context)?.isCurrent ?? true))
          c,
    ];
    list.sort((a, b) {
      final ra = a._node.rect, rb = b._node.rect;
      final dy = ra.top.round() - rb.top.round();
      return dy != 0 ? dy : ra.left.compareTo(rb.left);
    });
    return list;
  }

  /// Focus the first card after this frame. [force] (a page switch) moves
  /// focus off anything but a text field; otherwise only when nothing on the
  /// page has focus yet (first cards arriving after a load).
  static void _focusFirst({required bool force}) {
    if (_pending) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      final p = FocusManager.instance.primaryFocus;
      if (p?.context?.findAncestorStateOfType<EditableTextState>() != null) {
        return;
      }
      if (!force && p != null && p is! FocusScopeNode) return;
      final cards = _visible();
      if (cards.isNotEmpty) cards.first._focus();
    });
  }

  static void _onPageChanged() => _focusFirst(force: true);

  void _focus() {
    _node.requestFocus();
    Scrollable.ensureVisible(context,
        duration: const Duration(milliseconds: 150));
  }

  void _step(int step) {
    final cards = _visible();
    final i = cards.indexOf(this);
    if (i < 0) return;
    cards[(i + step) % cards.length]._focus();
  }

  @override
  void initState() {
    super.initState();
    if (!isWindows) return;
    if (_mounted.isEmpty) tabSelectablePageChanged.addListener(_onPageChanged);
    _mounted.add(this);
    _focusFirst(force: false);
  }

  @override
  void dispose() {
    if (_mounted.remove(this) && _mounted.isEmpty) {
      tabSelectablePageChanged.removeListener(_onPageChanged);
    }
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onSelect = widget.onSelect;
    if (!isWindows || onSelect == null) return widget.child;
    return FocusableActionDetector(
      focusNode: _node,
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.tab): _StepIntent(1),
        SingleActivator(LogicalKeyboardKey.tab, shift: true): _StepIntent(-1),
      },
      actions: {
        ActivateIntent:
            CallbackAction<ActivateIntent>(onInvoke: (_) => onSelect()),
        _StepIntent:
            CallbackAction<_StepIntent>(onInvoke: (i) => _step(i.step)),
      },
      // Shown whenever focused, not only after a key press: the first card is
      // focused for the user on arrival, and they should see which one.
      onFocusChange: (v) => setState(() => _focused = v),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          border: _focused
              ? Border.all(color: AppColors.primary, width: 2.5)
              : null,
        ),
        child: ExcludeFocus(child: widget.child),
      ),
    );
  }
}
