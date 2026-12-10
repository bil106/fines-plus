import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

/// One Places autocomplete prediction: [title] is the street/place name,
/// [subtitle] the rest of the address (city, country).
typedef PlaceSuggestion = ({String placeId, String title, String subtitle});

/// Address search for the map screens, on the same legacy Places API (and
/// key) the nearby-station lookup already uses, so no extra API needs
/// enabling in the Google Cloud console.
class PlaceSearchService {
  PlaceSearchService(this._apiKey);

  final String _apiKey;

  /// Groups autocomplete requests and the final details lookup into one
  /// billed session, as Google recommends; renewed after every pick.
  String _sessionToken = _newSessionToken();

  static String _newSessionToken() =>
      DateTime.now().microsecondsSinceEpoch.toString();

  /// Predictions for [query], biased towards [near] (usually the user's
  /// position) so local addresses come first. Returns an empty list on any
  /// network/API error - the field then just shows "nothing found".
  Future<List<PlaceSuggestion>> suggestions(
    String query, {
    required String languageCode,
    LatLng? near,
  }) async {
    final uri = Uri.https('maps.googleapis.com', '/maps/api/place/autocomplete/json', {
      'input': query,
      'language': languageCode,
      'sessiontoken': _sessionToken,
      if (near != null) 'location': '${near.latitude},${near.longitude}',
      if (near != null) 'radius': '50000',
      'key': _apiKey,
    });
    try {
      final response = await http.get(uri);
      if (response.statusCode != 200) return const [];
      final data = json.decode(response.body) as Map<String, dynamic>;
      if (data['status'] != 'OK') {
        if (data['status'] != 'ZERO_RESULTS') {
          debugPrint('Places autocomplete: ${data['status']} — ${data['error_message']}');
        }
        return const [];
      }
      return (data['predictions'] as List)
          .whereType<Map<String, dynamic>>()
          .map((prediction) {
            final format = prediction['structured_formatting'] as Map<String, dynamic>?;
            final description = prediction['description'] as String? ?? '';
            return (
              placeId: prediction['place_id'] as String? ?? '',
              title: format?['main_text'] as String? ?? description,
              subtitle: format?['secondary_text'] as String? ?? '',
            );
          })
          .where((suggestion) => suggestion.placeId.isNotEmpty)
          .toList(growable: false);
    } catch (error) {
      debugPrint('Places autocomplete failed: $error');
      return const [];
    }
  }

  /// Coordinates of the picked [placeId], or null if they can't be resolved.
  Future<LatLng?> coordinates(String placeId) async {
    final uri = Uri.https('maps.googleapis.com', '/maps/api/place/details/json', {
      'place_id': placeId,
      'fields': 'geometry',
      'sessiontoken': _sessionToken,
      'key': _apiKey,
    });
    _sessionToken = _newSessionToken();
    try {
      final response = await http.get(uri);
      if (response.statusCode != 200) return null;
      final data = json.decode(response.body) as Map<String, dynamic>;
      final location = data['result']?['geometry']?['location'] as Map<String, dynamic>?;
      final lat = (location?['lat'] as num?)?.toDouble();
      final lng = (location?['lng'] as num?)?.toDouble();
      if (lat == null || lng == null) return null;
      return LatLng(lat, lng);
    } catch (error) {
      debugPrint('Places details failed: $error');
      return null;
    }
  }
}
