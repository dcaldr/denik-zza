import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:denik_zza/design_system/tokens/app_breakpoints.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/input/text_tools.dart';
import 'package:denik_zza/screens2/widgets/zza_scrollable.dart';
import 'package:denik_zza/utils/app_logger.dart';

class RestrictionsWidget extends StatefulWidget {
  final LogicInterface logic;
  final int? participantId;
  final bool isBounded; // Whether parent has bounded height (Flexible mode)

  const RestrictionsWidget({
    super.key,
    required this.logic,
    this.participantId,
    this.isBounded = false, // Default: assume scroll mode (unbounded)
  });

  @override
  State<RestrictionsWidget> createState() => _RestrictionsWidgetState();
}


class _RestrictionsWidgetState extends State<RestrictionsWidget> {
  late final LogicInterface _logic;
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String _ghostSuffix = ''; // For inline gray suggestion

  // References to Autocomplete's internal objects
  TextEditingController? _autocompleteController;
  FocusNode? _autocompleteFocusNode;
  VoidCallback? _textListener;

  // For preventing double-add: onSubmitted defers add, onSelected cancels it
  String? _pendingSubmitValue;
  bool _suppressNextSubmit = false;

  @override
  void initState() {
    super.initState();
    _logic = widget.logic;
    _fetchData();
    // ScrollController is passed to ZzaScrollable which handles the listeners
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _controller.dispose();
    // Clean up Autocomplete listener if registered
    if (_textListener != null && _autocompleteController != null) {
      _autocompleteController!.removeListener(_textListener!);
    }
    super.dispose();
  }

  Future<void> _fetchData() async {
    try {
      await _logic.fetchData(widget.participantId);
      if (!mounted) {
        return;
      }
      setState(() {});
    } catch (e, st) {
      // Log unexpected fetch errors for diagnostics but keep UI usable
      AppLogger.l.w('RestrictionsWidget: fetchData failed', error: e, stackTrace: st);
      if (mounted) {
        setState(() {});
      }
    }
  }

  void _addItem(String name) {
    if (name.trim().isEmpty) {
      return;
    }
    if (!mounted) {
      return;
    }
    final previousLength = _logic.items.length;
    setState(() {
      _logic.addItem(name);
      _controller.clear();
      _autocompleteController?.clear(); // Also clear visible TextField
      _ghostSuffix = ''; // Clear ghost on add
    });
    final wasAdded = _logic.items.length > previousLength;
    // Scroll to the newly added item at the bottom, or reveal an existing
    // duplicate entry when addItem deduplicated it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients && mounted) {
        final maxExtent = _scrollController.position.maxScrollExtent;
        double targetOffset = maxExtent;
        if (!wasAdded && _logic.items.isNotEmpty) {
          final normalized = name.trim().toLowerCase();
          final existingIndex = _logic.items
              .indexWhere((e) => e.trim().toLowerCase() == normalized);
          if (existingIndex == 0) {
            targetOffset = 0.0;
          } else if (existingIndex > 0 && _logic.items.length > 1) {
            targetOffset =
                maxExtent * (existingIndex / (_logic.items.length - 1));
          }
        }
        _scrollController.animateTo(
          targetOffset.clamp(0.0, maxExtent),
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// Update ghost text suffix for inline suggestion preview.
  void _updateGhostSuffix(String input) {
    if (input.isEmpty) {
      if (_ghostSuffix.isNotEmpty && mounted) setState(() => _ghostSuffix = '');
      return;
    }
    final normalizedInput = TextTools.normText(input);
    final match = _logic.names.firstWhere(
      (n) => TextTools.normText(n).startsWith(normalizedInput),
      orElse: () => '',
    );
    final newSuffix = match.isNotEmpty && match.length > input.length
        ? match.substring(input.length)
        : '';
    if (newSuffix != _ghostSuffix && mounted) {
      setState(() => _ghostSuffix = newSuffix);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unboundedListHeight = AppBreakpoints.getListHeight(
      context,
      itemCount: 2,
      peekRatio: 0.5,
      dense: true,
    );

    // Structure depends on whether parent provides bounded height
    // BOUNDED: Column(max) fills parent, Flexible list fills remaining (groups components at top)
    // UNBOUNDED: Column(min) shrink-wraps, typography-scaled fixed height list
    return Column(
      mainAxisSize: widget.isBounded ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _logic.getText(),
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: AppSpacing.xs),

        // List: Flexible (no forced minHeight) in bounded mode to avoid overflow
        // on tight desktop windows; typography-scaled SizedBox in unbounded mode.
        if (widget.isBounded)
          Flexible(
            child: _buildListContent(shrinkWrap: true),
          )
        else
          _buildBoundedList(unboundedListHeight),

        // Input area
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildAutocomplete()),
              const SizedBox(width: AppSpacing.s),
              _buildAddButton(),
            ],
          ),
        ),
      ],
    );
  }

  /// Builds fixed-height list for UNBOUNDED (scroll) mode only.
  /// In bounded mode, Flexible and ConstrainedBox are used instead (see build method).
  Widget _buildBoundedList(double minListHeight) {
    return SizedBox(
      height: minListHeight,
      child: _buildListContent(shrinkWrap: false),
    );
  }

  /// Builds the actual list content with standard scroll signaling
  Widget _buildListContent({bool shrinkWrap = false}) {
    // Wrap ZzaScrollable with Scrollbar so the thumb renders ON TOP of the gradients
    // This requires ZzaScrollable to bubble scroll events or share controller.
    // ZzaScrollable uses the SAME controller, so Scrollbar here works perfectly.
    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true, // Always visible hint
      child: ZzaScrollable(
        controller: _scrollController,
        child: ListView.builder(
          controller: _scrollController,
          shrinkWrap: shrinkWrap, // Let it shrink wrap if requested in bounded layouts
          physics: const ClampingScrollPhysics(),
          itemCount: _logic.items.length,
          itemBuilder: (context, index) {
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.check_circle_outline, size: 16),
              title: Text(
                _logic.items[index],
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildAutocomplete() {
    return Autocomplete<String>(
      optionsBuilder: (TextEditingValue textEditingValue) {
        if (textEditingValue.text.isEmpty) {
          return const Iterable<String>.empty();
        }
        return _logic.names.where((name) {
          return name
              .toLowerCase()
              .contains(textEditingValue.text.toLowerCase());
        });
      },
      onSelected: (selection) {
        // Cancel any pending submit from onSubmitted (prevents double-add)
        _pendingSubmitValue = null;
        _suppressNextSubmit = true;
        // Add the selected suggestion
        _addItem(selection);
        // Clear the autocomplete's text field after frame and retain focus
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _autocompleteController?.clear();
          setState(() => _ghostSuffix = '');
          _autocompleteFocusNode?.requestFocus();
        });
      },
      fieldViewBuilder:
          (context, textEditingController, focusNode, onFieldSubmitted) {
        _autocompleteFocusNode = focusNode;
        // Register listener ONLY ONCE (Fix listener accumulation bug)
        if (_autocompleteController != textEditingController) {
          // Remove old listener if controller changed
          if (_textListener != null && _autocompleteController != null) {
            _autocompleteController!.removeListener(_textListener!);
          }
          _autocompleteController = textEditingController;
          _textListener = () {
            if (_controller.text != textEditingController.text) {
              _controller.text = textEditingController.text;
            }
            _updateGhostSuffix(textEditingController.text);
            if (_suppressNextSubmit && textEditingController.text.isNotEmpty) {
              _suppressNextSubmit = false;
            }
          };
          textEditingController.addListener(_textListener!);
        }

        // Key for E2E testing - allows testing robots to find this field
        // Wrap in Focus to capture Enter and Tab keys
        return Focus(
          skipTraversal: true, // Don't include in tab traversal
          onKeyEvent: (node, event) {
            if (event is KeyDownEvent) {
              if (event.logicalKey == LogicalKeyboardKey.enter ||
                  event.logicalKey == LogicalKeyboardKey.numpadEnter) {
                final text = textEditingController.text.trim();
                if (text.isNotEmpty) {
                  _pendingSubmitValue = null;
                  _suppressNextSubmit = false;
                  _addItem(text);
                  textEditingController.clear();
                  _autocompleteController?.clear();
                  setState(() => _ghostSuffix = '');
                  onFieldSubmitted(); // Close autocomplete dropdown
                  focusNode.requestFocus(); // Keep focus in input
                  return KeyEventResult.handled;
                }
              }
              if (event.logicalKey == LogicalKeyboardKey.tab) {
                // Tab autocomplete with diacritics support
                final normalizedInput =
                    TextTools.normText(textEditingController.text);
                if (normalizedInput.isEmpty) return KeyEventResult.ignored;

                final match = _logic.names.firstWhere(
                  (n) => TextTools.normText(n).contains(normalizedInput),
                  orElse: () => '',
                );
                if (match.isNotEmpty) {
                  textEditingController.text = match;
                  textEditingController.selection = TextSelection.collapsed(
                    offset: match.length,
                  );
                  return KeyEventResult.handled; // Consume Tab
                }
              }
            }
            return KeyEventResult.ignored;
          },
          child: Stack(
            children: [
              // TextField first (at bottom of stack)
              TextField(
                key: Key('RestrictionsWidget_${_logic.getText()}_input'),
                controller: textEditingController,
                focusNode: focusNode,
                textInputAction:
                    TextInputAction.done, // Enable Enter submission
                onSubmitted: (value) {
                  if (_suppressNextSubmit) {
                    _suppressNextSubmit = false;
                    return;
                  }
                  // Defer add to next frame - allows onSelected to cancel if it fires
                  _pendingSubmitValue = value;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted) return;
                    // Only add if onSelected didn't cancel it
                    if (_pendingSubmitValue != null) {
                      _addItem(_pendingSubmitValue!);
                      _pendingSubmitValue = null;
                      textEditingController.clear();
                      _autocompleteController?.clear();
                      setState(() => _ghostSuffix = '');
                      onFieldSubmitted(); // Close autocomplete dropdown
                      focusNode.requestFocus();
                    }
                  });
                },
                decoration: const InputDecoration(
                  labelText: 'Zadejte položku',
                  // Border and styling handled by ZzaTheme
                ),
              ),
              // Ghost text overlay second (on top with IgnorePointer)
              if (_ghostSuffix.isNotEmpty)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Padding(
                      // Match TextField's text baseline (title medium with label)
                      padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
                      child: Row(
                        children: [
                          // Invisible spacer for typed text width
                          Text(
                            textEditingController.text,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  color: Colors.transparent,
                                ),
                          ),
                          // Gray ghost suffix
                          Flexible(
                            child: Text(
                              _ghostSuffix,
                              overflow: TextOverflow.clip,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    color: Colors.grey.shade400,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAddButton() {
    // Key for E2E testing - allows testing robots to tap add button
    return IconButton(
      key: Key('RestrictionsWidget_${_logic.getText()}_add_button'),
      icon: const Icon(Icons.add_circle),
      color: Theme.of(context).primaryColor,
      tooltip: 'Přidat',
      onPressed: () {
        // Cancel any pending submit from Enter key (prevents double-add)
        _pendingSubmitValue = null;
        _suppressNextSubmit = false;

        // Use autocomplete's controller directly to avoid sync race condition
        // Falls back to _controller if autocomplete not yet built
        final text = _autocompleteController?.text ?? _controller.text;

        _addItem(text);
      },
    );
  }
}

abstract class LogicInterface {
  Future<void> fetchData([int? participantId]);
  void addItem(String name);
  List<String> get items;
  List<String> get names;
  String getText();
  Future<void> update();
}
