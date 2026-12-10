import 'dart:async';

import 'package:core_localization/generated/l10n.dart';
import 'package:design_system/constants/app_borders.dart';
import 'package:design_system/constants/app_spacers.dart';
import 'package:fines_plus/features/maintenance/data/place_search_service.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Search field floating over a map: type an address, pick a suggestion,
/// and [onSelected] gets its coordinates, title and the rest of its address.
class AddressSearchField extends StatefulWidget {
  const AddressSearchField({
    super.key,
    required this.service,
    required this.onSelected,
    this.near,
  });

  final PlaceSearchService service;

  /// Biases suggestions towards this point (the user's position).
  final LatLng? near;

  final void Function(LatLng position, String title, String subtitle) onSelected;

  @override
  State<AddressSearchField> createState() => _AddressSearchFieldState();
}

class _AddressSearchFieldState extends State<AddressSearchField> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  Timer? _debounce;
  int _requestToken = 0;
  bool _isLoading = false;
  List<PlaceSuggestion> _suggestions = const [];

  @override
  void initState() {
    super.initState();
    // Hide the suggestions when the field loses focus (e.g. a map tap).
    _focusNode.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    final query = value.trim();
    _debounce?.cancel();
    final requestToken = ++_requestToken;
    if (query.isEmpty) {
      setState(() {
        _isLoading = false;
        _suggestions = const [];
      });
      return;
    }
    setState(() => _isLoading = true);
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final suggestions = await widget.service.suggestions(
        query,
        languageCode: Localizations.localeOf(context).languageCode,
        near: widget.near,
      );
      if (!mounted || requestToken != _requestToken) return;
      setState(() {
        _isLoading = false;
        _suggestions = suggestions;
      });
    });
  }

  Future<void> _select(PlaceSuggestion suggestion) async {
    _focusNode.unfocus();
    setState(() => _isLoading = true);
    final position = await widget.service.coordinates(suggestion.placeId);
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _suggestions = const [];
      _controller.text = suggestion.title;
    });
    if (position != null) widget.onSelected(position, suggestion.title, suggestion.subtitle);
  }

  void _clear() {
    _debounce?.cancel();
    _requestToken++;
    _controller.clear();
    setState(() {
      _isLoading = false;
      _suggestions = const [];
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _controller.text.trim();
    final showDropdown = _isLoading || (query.isNotEmpty && _focusNode.hasFocus);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          elevation: 4,
          color: theme.colorScheme.surface,
          borderRadius: AppBorders.radiusLarge,
          child: TextField(
            controller: _controller,
            focusNode: _focusNode,
            textInputAction: TextInputAction.search,
            onChanged: _onQueryChanged,
            decoration: InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              hintText: S.of(context).search_address_hint,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(icon: const Icon(Icons.close), onPressed: _clear),
            ),
          ),
        ),
        if (showDropdown) ...[
          AppSpacers.verticalSmallMedium,
          Material(
            elevation: 4,
            color: theme.colorScheme.surface,
            borderRadius: AppBorders.radiusLarge,
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: _isLoading
                  ? const LinearProgressIndicator()
                  : _suggestions.isEmpty
                      ? ListTile(title: Text(S.of(context).nothing_found))
                      : ListView.builder(
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          itemCount: _suggestions.length,
                          itemBuilder: (context, index) {
                            final suggestion = _suggestions[index];
                            return ListTile(
                              dense: true,
                              leading: const Icon(Icons.place_outlined),
                              title: Text(suggestion.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: suggestion.subtitle.isEmpty
                                  ? null
                                  : Text(suggestion.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                              onTap: () => _select(suggestion),
                            );
                          },
                        ),
            ),
          ),
        ],
      ],
    );
  }
}
