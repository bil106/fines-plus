import 'package:design_system/widget/app_back_button.dart';
import 'dart:convert';

import 'package:core_localization/generated/l10n.dart';
import 'package:fines_plus/core/config/app_config.dart';
import '../../../../../env/env.dart';
import 'package:fines_plus/features/maintenance/presentation/widgets/directions_fab.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

class ServiceMapScreen extends StatefulWidget {
  final LatLng? focusPosition;
  final String? focusName;
  const ServiceMapScreen({super.key, this.focusPosition, this.focusName});

  @override
  State<ServiceMapScreen> createState() => _ServiceMapScreenState();
}

class _ServiceMapScreenState extends State<ServiceMapScreen> {
  GoogleMapController? _mapController;
  LatLng? _currentPosition;
  final Set<Marker> _markers = {};
  final String _apiKey = Env.mapApiKey;

@override
  void initState() {
    super.initState();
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
          _markers.add(
            Marker(
              markerId: MarkerId('service_$i'),
              position: LatLng(service['lat'], service['lng']),
              icon: BitmapDescriptor.defaultMarkerWithHue(hue),
              infoWindow: InfoWindow(
                title: service['name'] ?? S.of(context).service_station,
                snippet:
                    '${service['vicinity'] ?? S.of(context).address_not_specified}${service['rating'] != null ? ', rating: $rating' : ''}',
              ),
            ),
          );
        }

        if (widget.focusPosition != null) {
          _markers.add(
            Marker(
              markerId: const MarkerId('focus_service'),
              position: widget.focusPosition!,
              infoWindow: InfoWindow(title: widget.focusName ?? S.of(context).selected_service_station),
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
            ),
          );

          _mapController?.animateCamera(CameraUpdate.newLatLngZoom(widget.focusPosition!, 16));
        }
      });
    } catch (e) {
      if (kDebugMode) print("Error getting geolocation: $e");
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
          : GoogleMap(
              onMapCreated: (controller) => _mapController = controller,
              myLocationEnabled: true,
              markers: _markers,
              initialCameraPosition: CameraPosition(
                target: _currentPosition ?? const LatLng(50.4501, 30.5234),
                zoom: 14,
              ),
            ),
      floatingActionButton: DirectionsFab(focusPosition: widget.focusPosition),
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

