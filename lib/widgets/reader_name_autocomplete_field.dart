import 'package:flutter/gestures.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../core/theme/category_colors.dart';
import '../models/saved_reader.dart';

/// Reader name input field with a compact type-ahead pill bar backed by
/// session-scoped [SavedReader]s.
///
/// Uses a dedicated per-instance [TapRegion] group plus explicit active-session
/// tracking so Linux GTK AT-SPI accessibility focus loss or tap-outside timing
/// never unmounts a suggestion pill mid-click before selection completes.
class ReaderNameAutocompleteField extends StatefulWidget {
  final TextEditingController controller;
  final List<SavedReader> savedReaders;
  final ValueChanged<SavedReader> onSavedReaderSelected;
  final Key? fieldKey;
  final String labelText;
  final String? errorText;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final IconData prefixIcon;
  final Color Function(String categoryId)? categoryColor;

  const ReaderNameAutocompleteField({
    super.key,
    required this.controller,
    required this.savedReaders,
    required this.onSavedReaderSelected,
    this.fieldKey,
    this.labelText = 'Reader Name',
    this.errorText,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    this.prefixIcon = Icons.person,
    this.categoryColor,
  });

  @override
  State<ReaderNameAutocompleteField> createState() =>
      _ReaderNameAutocompleteFieldState();
}

class _ReaderNameAutocompleteFieldState
    extends State<ReaderNameAutocompleteField> {
  final FocusNode _focusNode = FocusNode();
  final Object _tapGroupId = Object();
  bool _isFieldActive = false;
  bool _suppressSuggestions = false;

  @override
  void initState() {
    super.initState();
    _suppressSuggestions = widget.controller.text.trim().isNotEmpty;
    _isFieldActive = false;
    _focusNode.addListener(_handleFocusChange);
    widget.controller.addListener(_handleTextChange);
  }

  @override
  void didUpdateWidget(covariant ReaderNameAutocompleteField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleTextChange);
      widget.controller.addListener(_handleTextChange);
      _suppressSuggestions = widget.controller.text.trim().isNotEmpty;
      _isFieldActive = false;
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    widget.controller.removeListener(_handleTextChange);
    _focusNode.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (!mounted) return;
    if (_focusNode.hasFocus && !_isFieldActive) {
      setState(() => _isFieldActive = true);
    }
  }

  void _handleTextChange() {
    if (!mounted) return;
    setState(() {
      if (widget.controller.text.isEmpty) {
        _suppressSuggestions = false;
      }
    });
  }

  List<SavedReader> _matchingSuggestions() {
    if (widget.savedReaders.isEmpty ||
        _suppressSuggestions ||
        !_isFieldActive) {
      return const [];
    }
    final query = widget.controller.text.trim().toLowerCase();
    if (query.isEmpty) {
      return const [];
    }

    final prefixMatches = <SavedReader>[];
    final containsMatches = <SavedReader>[];
    for (final reader in widget.savedReaders) {
      final norm = reader.normalizedKey;
      if (norm.startsWith(query)) {
        prefixMatches.add(reader);
      } else if (norm.contains(query)) {
        containsMatches.add(reader);
      }
    }
    return [...prefixMatches, ...containsMatches].take(5).toList();
  }

  void _selectSuggestion(SavedReader saved) {
    if (_suppressSuggestions && !_isFieldActive) return;
    setState(() {
      _suppressSuggestions = true;
      _isFieldActive = false;
    });
    widget.controller.value = TextEditingValue(
      text: saved.name,
      selection: TextSelection.collapsed(offset: saved.name.length),
      composing: TextRange.empty,
    );
    widget.onSavedReaderSelected(saved);
  }

  @override
  Widget build(BuildContext context) {
    final suggestions = _matchingSuggestions();
    final colorFor = widget.categoryColor ?? CategoryColors.forId;

    return TapRegion(
      groupId: _tapGroupId,
      onTapOutside: (_) {
        if (_isFieldActive && mounted) {
          setState(() => _isFieldActive = false);
        }
        _focusNode.unfocus();
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: widget.fieldKey,
            groupId: _tapGroupId,
            controller: widget.controller,
            focusNode: _focusNode,
            autofocus: widget.autofocus,
            style: const TextStyle(fontSize: 18),
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: widget.labelText,
              labelStyle: const TextStyle(fontSize: 16),
              border: const OutlineInputBorder(),
              prefixIcon: Icon(widget.prefixIcon),
              errorText: widget.errorText,
              errorStyle: const TextStyle(fontSize: 14),
            ),
            onTap: () {
              if (!_isFieldActive) {
                setState(() => _isFieldActive = true);
              }
            },
            onChanged: (value) {
              if (_suppressSuggestions || !_isFieldActive) {
                setState(() {
                  _suppressSuggestions = false;
                  _isFieldActive = true;
                });
              }
              widget.onChanged?.call(value);
            },
            onSubmitted: widget.onSubmitted,
          ),
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: 6),
            ExcludeFocus(
              child: Material(
                key: const Key('saved_reader_suggestions'),
                color: Colors.deepPurple.shade50,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: Colors.deepPurple.shade200),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Saved readers — tap to fill:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.deepPurple.shade800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final saved in suggestions)
                            _buildSuggestionPill(saved, colorFor),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSuggestionPill(
    SavedReader saved,
    Color Function(String categoryId) colorFor,
  ) {
    final badgeColor = colorFor(saved.categoryId);
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        if (event.kind == PointerDeviceKind.mouse &&
            event.buttons == kPrimaryMouseButton) {
          _selectSuggestion(saved);
        }
      },
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: badgeColor.withValues(alpha: 0.5)),
        ),
        child: InkWell(
          key: ValueKey('saved_reader_option_${saved.normalizedKey}'),
          canRequestFocus: false,
          mouseCursor: SystemMouseCursors.click,
          onTap: () => _selectSuggestion(saved),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    shape: BoxShape.circle,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Text(
                        saved.categoryId,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    saved.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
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
