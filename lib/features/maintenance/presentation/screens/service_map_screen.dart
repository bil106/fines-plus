import 'package:design_system/widget/app_back_button.dart';
import 'dart:convert';

import 'package:core_localization/generated/l10n.dart';
import 'package:design_system/constants/app_spacers.dart';
import 'package:fines_plus/core/config/app_config.dart';
import '../../../../../env/env.dart';
import 'package:fines_plus/features/maintenance/data/place_search_service.dart';
import 'package:fines_plus/features/maintenance/presentation/widgets/address_search_field.dart';
import 'package:fines_plus/features/maintenance/presentation/widgets/directions_fab.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

/// Nearby service stations on a map. The user picks a place - a station
/// marker, a map tap or an address search - and "Done" pops the screen with
/// that place as one line ("name, address"); back pops with null.
class ServiceMapScreen extends StatefulWidget {
  final LatLng? focusPosition;
  final String? focusName;
  final String? focusAddress;
  const ServiceMapScreen({super.key, this.focusPosition, this.focusName, this.focusAddress});

  @override
  State<ServiceMapScreen> createState() => _ServiceMapScreenState();
}

class _ServiceMapScreenState extends State<ServiceMapScreen> {
  GoogleMapController? _mapController;
  LatLng? _currentPosition;
  final Set<Marker> _markers = {};
  final String _apiKey = Env.mapApiKey;
  late final _placeSearch = PlaceSearchService(_apiKey);

  LatLng? _pickedPosition;
  String? _pickedTitle;
  String? _pickedAddress;
  bool _resolvingAddress = false;

@override
  void initState() {
    super.initState();
    _pickedPosition = widget.focusPosition;
    _pickedTitle = widget.focusPosition == null ? null : widget.focusName;
    _pickedAddress = widget.focusAddress;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _init();
    });
  }


  Future<void> _init() async {
    await _checkLocationPermission();
    if (!mounted) return;
    await _getCurrentLocation();
  }
@override
  void dispose() {
    _mapController = null;
    super.dispose();
  }

  Future<void> _getCurrentLocation() async {
    final market = context.read<AppConfig>().market;
    try {
      final position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      if (!mounted) return;
      final current = LatLng(position.latitude, position.longitude);

      setState(() {
        _currentPosition = current;
        _markers.add(
          Marker(
            markerId: const MarkerId('my_location'),
            position: current,
            infoWindow:  InfoWindow(title: S.of(context).my_position),
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
          ),
        );
      });

      if (_mapController != null) {
        _mapController!.animateCamera(CameraUpdate.newLatLngZoom(current, 14));
      }

     
      final services = await fetchNearbyServices(current, _apiKey, market: market);
      if (!mounted) return;
      setState(() {
        _addServiceMarkers(services);

        if (widget.focusPosition != null) {
          _markers.add(
            Marker(
              markerId: const MarkerId('focus_service'),
              position: widget.focusPosition!,
              infoWindow: InfoWindow(title: widget.focusName ?? S.of(context).selected_service_station),
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
              onTap: () => _pick(
                widget.focusPosition!,
                widget.focusName ?? S.of(context).selected_service_station,
                widget.focusAddress,
              ),
            ),
          );

          _mapController?.animateCamera(CameraUpdate.newLatLngZoom(widget.focusPosition!, 16));
        }
      });
    } catch (e) {
      if (kDebugMode) print("Error getting geolocation: $e");
    }
  }

  void _addServiceMarkers(List<Map<String, dynamic>> services) {
    for (int i = 0; i < services.length; i++) {
      final service = services[i];
      final rating = (service['rating'] ?? 0).toDouble();
      double hue;
      if (rating >= 4.5) {
        hue = BitmapDescriptor.hueGreen;
      } else if (rating >= 3.5) {
        hue = BitmapDescriptor.hueYellow;
      } else {
        hue = BitmapDescriptor.hueRed;
      }
      final position = LatLng(service['lat'], service['lng']);
      final name = service['name'] as String? ?? S.of(context).service_station;
      _markers.add(
        Marker(
          markerId: MarkerId('service_$i'),
          position: position,
          icon: BitmapDescriptor.defaultMarkerWithHue(hue),
          onTap: () => _pick(position, name, service['vicinity'] as String?),
          infoWindow: InfoWindow(
            title: name,
            snippet:
                '${service['vicinity'] ?? S.of(context).address_not_specified}${service['rating'] != null ? ', rating: $rating' : ''}',
          ),
        ),
      );
    }
  }

  /// Makes [position] the picked place shown in the bottom card. A violet
  /// pin is dropped for points that aren't a station marker already.
  void _pick(LatLng position, String title, String? address, {bool dropPin = false}) {
    setState(() {
      _pickedPosition = position;
      _pickedTitle = title;
      _pickedAddress = address;
      _resolvingAddress = false;
      _markers.removeWhere((marker) => marker.markerId.value == 'picked_point');
      if (dropPin) {
        _markers.add(
          Marker(
            markerId: const MarkerId('picked_point'),
            position: position,
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet),
          ),
        );
      }
    });
  }

  /// A tap on an empty spot of the map picks it, with the address looked up
  /// by the platform geocoder (coordinates if there is none).
  Future<void> _onMapTap(LatLng position) async {
    FocusScope.of(context).unfocus();
    _pick(position, '', null, dropPin: true);
    setState(() => _resolvingAddress = true);
    String title = '${position.latitude.toStringAsFixed(5)}, ${position.longitude.toStringAsFixed(5)}';
    String? address;
    try {
      final marks = await placemarkFromCoordinates(position.latitude, position.longitude);
      if (marks.isNotEmpty) {
        final mark = marks.first;
        final street = [mark.street, mark.name].firstWhere(
          (value) => value != null && value.isNotEmpty,
          orElse: () => null,
        );
        if (street != null) title = street;
        address = {mark.locality, mark.administrativeArea, mark.country}
            .where((value) => value != null && value.isNotEmpty && value != street)
            .join(', ');
      }
    } catch (e) {
      if (kDebugMode) print("Reverse geocoding failed: $e");
    }
    if (!mounted || _pickedPosition != position) return;
    _pick(position, title, address, dropPin: true);
  }

  /// The picked place as the one line saved with the record.
  String get _pickedLabel {
    final address = _pickedAddress ?? '';
    return address.isEmpty || address == _pickedTitle ? _pickedTitle! : '$_pickedTitle, $address';
  }

  /// Moves the map to an address picked in the search field, picks it, and
  /// replaces the nearby-station markers with the ones around that address.
  Future<void> _onAddressSelected(LatLng position, String title, String subtitle) async {
    final market = context.read<AppConfig>().market;
    setState(() => _markers.removeWhere((marker) => marker.markerId.value.startsWith('service_')));
    _pick(position, title, subtitle, dropPin: true);
    _mapController?.animateCamera(CameraUpdate.newLatLngZoom(position, 14));
    try {
      final services = await fetchNearbyServices(position, _apiKey, market: market);
      if (!mounted) return;
      setState(() => _addServiceMarkers(services));
    } catch (e) {
      if (kDebugMode) print("Error loading services near searched address: $e");
    }
  }

  Future<void> _checkLocationPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: ModalRoute.of(context)?.canPop == true
            ? const AppBackButton()
            : null,
        title: Text(S.of(context).service_station_nearby),
      ),
      body: _currentPosition == null
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                GoogleMap(
                  onMapCreated: (controller) => _mapController = controller,
                  onTap: _onMapTap,
                  myLocationEnabled: true,
                  markers: _markers,
                  // Keeps Google's own controls clear of the search field.
                  padding: const EdgeInsets.only(top: 72),
                  initialCameraPosition: CameraPosition(
                    target: _currentPosition ?? const LatLng(50.4501, 30.5234),
                    zoom: 14,
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 16,
                  right: 16,
                  child: AddressSearchField(
                    service: _placeSearch,
                    near: _currentPosition,
                    onSelected: _onAddressSelected,
                  ),
                ),
              ],
            ),
      bottomNavigationBar: _currentPosition == null ? null : _buildPickedCard(),
      floatingActionButton: DirectionsFab(focusPosition: _pickedPosition),
    );
  }

  Widget _buildPickedCard() {
    final theme = Theme.of(context);
    final s = S.of(context);
    final title = _pickedTitle;
    final hasPick = title != null && title.isNotEmpty && !_resolvingAddress;
    return Material(
      elevation: 8,
      color: theme.colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.place, color: theme.colorScheme.primary),
                  AppSpacers.horizontalMedium,
                  Expanded(
                    child: _resolvingAddress
                        ? const LinearProgressIndicator()
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                hasPick ? title : s.pick_place_hint,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: hasPick
                                    ? theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)
                                    : theme.textTheme.bodyMedium,
                              ),
                              if (hasPick && (_pickedAddress ?? '').isNotEmpty)
                                Text(
                                  _pickedAddress!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
              AppSpacers.verticalMedium,
              ElevatedButton(
                onPressed: hasPick ? () => Navigator.of(context).pop(_pickedLabel) : null,
                child: Text(s.done),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
/// The Russian "автосервис" keyword narrows results for Ukraine only; in other
/// markets it would filter out local, non-Cyrillic garages, so `car_repair`
/// alone is used there.
Future<List<Map<String, dynamic>>> fetchNearbyServices(LatLng location, String apiKey, {String market = 'UA'}) async {
  final url =
      'https://maps.googleapis.com/maps/api/place/nearbysearch/json'
      '?location=${location.latitude},${location.longitude}'
      '&radius=3000'
      '&type=car_repair'
      '${market == 'UA' ? '&keyword=автосервис' : ''}'
      '&key=$apiKey';

  final response = await http.get(Uri.parse(url));

  if (response.statusCode == 200) {
    final data = json.decode(response.body);
    if (data['status'] == 'ZERO_RESULTS') return [];
    if (data['status'] != 'OK') {
      if (kDebugMode) {
        print("Error from Google API: ${data['status']} — ${data['error_message']}");
      }
      throw StateError('Could not load nearby services');
    }

    final results = data['results'] as List;

    final services = results.map((place) {
      final loc = place['geometry']['location'];
      return {
        'lat': loc['lat'],
        'lng': loc['lng'],
        'name': place['name'],
        'vicinity': place['vicinity'],
        'rating': (place['rating'] ?? 0).toDouble(),
      };
    }).toList();


    services.sort((a, b) => b['rating'].compareTo(a['rating']));

  return services;
  } else {
    throw Exception("Error loading services");
  }
}

