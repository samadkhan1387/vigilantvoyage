import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_floating_search_bar_2/material_floating_search_bar_2.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:provider/provider.dart';
import 'package:vigilantvoyage/screens/weather/weatherProvider.dart';
import 'package:vigilantvoyage/config/constants.dart';
import 'AdditionalInfo.dart';
import 'WeatherInfoHeader.dart';
import 'locationError.dart';
import 'mainWeatherInfo.dart';
import 'requestError.dart';

class WeatherScreen extends StatefulWidget {
  const WeatherScreen({super.key});

  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen> {
  FloatingSearchBarController fsc = FloatingSearchBarController();

  @override
  void initState() {
    super.initState();
    requestWeather();
  }

  Future<void> requestWeather() async {
    await Provider.of<WeatherProvider>(context, listen: false)
        .getWeatherData(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          "Weather",
          style: GoogleFonts.urbanist(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Consumer<WeatherProvider>(
          builder: (context, weatherProv, _) {
            if (!weatherProv.isLoading &&
                !weatherProv.isLocationserviceEnabled) {
              return const LocationServiceErrorDisplay();
            }
            if (!weatherProv.isLoading &&
                weatherProv.locationPermission != LocationPermission.always &&
                weatherProv.locationPermission !=
                    LocationPermission.whileInUse) {
              return const LocationPermissionErrorDisplay();
            }

            if (weatherProv.isRequestError) return const RequestErrorDisplay();

            if (weatherProv.isSearchError) return SearchErrorDisplay(fsc: fsc);

            return Stack(
              children: [
                ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(16.0).copyWith(
                    top: kToolbarHeight +
                        MediaQuery.viewPaddingOf(context).top +
                        24.0,
                  ),
                  children: const [
                    WeatherInfoHeader(),
                    SizedBox(height: 10.0),
                    MainWeatherInfo(),
                    SizedBox(height: 10.0),
                    AdditionalinfoInfo(),
                  ],
                ),
                CustomSearchBar(fsc: fsc),
              ],
            );
          },
        ),
      ),
    );
  }
}

class CustomSearchBar extends StatefulWidget {
  final FloatingSearchBarController fsc;
  const CustomSearchBar({
    super.key,
    required this.fsc,
  });

  @override
  State<CustomSearchBar> createState() => _CustomSearchBarState();
}

class _CustomSearchBarState extends State<CustomSearchBar> {
  final List<String> _citiesSuggestion = [
    'Islamabad',
    'Lahore',
    'Karachi',
    'Peshawar',
    'Rawalpindi',
    'Hyderabad',
    'Taxila'
  ];

  @override
  Widget build(BuildContext context) {
    return FloatingSearchBar(
      backgroundColor: Colors.white,
      controller: widget.fsc,
      hint: 'Search...',
      clearQueryOnClose: false,
      scrollPadding: const EdgeInsets.only(top: 16.0, bottom: 56.0),
      transitionDuration: const Duration(milliseconds: 400),
      borderRadius: BorderRadius.circular(10.0),
      // transitionCurve: Curves.easeInOut,
      accentColor: primary,
      hintStyle: regularText,
      queryStyle: regularText,
      elevation: 2.0,
      height: 55.0, // Increased search bar height
      border: BorderSide(color: Colors.grey[300]!),
      automaticallyImplyBackButton:
          false, // Hides the back icon// Light grey border
      onQueryChanged: (query) {},
      onSubmitted: (query) async {
        widget.fsc.close();
        await Provider.of<WeatherProvider>(context, listen: false)
            .searchWeather(query);
      },
      actions: [
        const FloatingSearchBarAction(
          showIfOpened: false,
          child: PhosphorIcon(
            PhosphorIconsBold.magnifyingGlass,
            color: primary,
          ),
        ),
        FloatingSearchBarAction.icon(
          showIfClosed: false,
          showIfOpened: true,
          icon: const PhosphorIcon(
            PhosphorIconsBold.x,
            color: primary,
          ),
          onTap: () {
            if (widget.fsc.query.isEmpty) {
              widget.fsc.close();
            } else {
              widget.fsc.clear();
            }
          },
        ),
      ],
      builder: (context, transition) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(8.0),
          child: Material(
            color: Colors.white,
            elevation: 4.0,
            child: ListView.separated(
              shrinkWrap: true,
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: _citiesSuggestion.length,
              itemBuilder: (context, index) {
                String data = _citiesSuggestion[index];
                return InkWell(
                  onTap: () async {
                    widget.fsc.query = data;
                    widget.fsc.close();
                    await Provider.of<WeatherProvider>(context, listen: false)
                        .searchWeather(data);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(22.0),
                    child: Row(
                      children: [
                        const PhosphorIcon(PhosphorIconsFill.mapPin),
                        const SizedBox(width: 22.0),
                        Text(data, style: mediumText),
                      ],
                    ),
                  ),
                );
              },
              separatorBuilder: (context, index) => const Divider(
                thickness: 1.0,
                height: 0.0,
              ),
            ),
          ),
        );
      },
    );
  }
}
