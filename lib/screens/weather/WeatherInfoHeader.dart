import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:vigilantvoyage/screens/weather/extensions.dart';
import 'package:vigilantvoyage/screens/weather/weatherProvider.dart';

import 'package:vigilantvoyage/config/constants.dart';
import 'customShimmer.dart';

class WeatherInfoHeader extends StatelessWidget {
  static const double boxWidth = 52.0;
  static const double boxHeight = 40.0;

  const WeatherInfoHeader({super.key});
  @override
  Widget build(BuildContext context) {
    return Consumer<WeatherProvider>(
      builder: (context, weatherProv, _) {
        return Container(
          decoration: BoxDecoration(
            color: const Color(0xFFEEF7FF),
            borderRadius: BorderRadius.circular(10), // Rounded corners
          ),
          padding: const EdgeInsets.all(8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              weatherProv.isLoading
                  ? Expanded(
                      child: CustomShimmer(
                        height: 48.0,
                        borderRadius: BorderRadius.circular(10.0),
                      ),
                    )
                  : Expanded(
                      child: Builder(builder: (context) {
                        final weather = weatherProv.weather;
                        final double temperature = weatherProv.isCelsius
                            ? weather.temp
                            : weather.temp.toFahrenheit();
                        final String fallbackCountry =
                            Country.tryParse(weather.countryCode)?.name ??
                                weather.countryCode;
                        final String locationDisplay =
                            weatherProv.preciseLocationName ??
                                '${weather.city}, $fallbackCountry';
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              locationDisplay,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.urbanist(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 4.0),
                            FittedBox(
                              child: Text(
                                DateFormat('EEEE MMM dd, y  hh:mm a')
                                    .format(DateTime.now()),
                                style: regularText.copyWith(
                                    color: Colors.grey.shade800),
                              ),
                            ),
                            const SizedBox(height: 4.0),
                            FittedBox(
                              child: Text(
                                'Current ${temperature.toStringAsFixed(1)}${weatherProv.measurementUnit} - ${weather.description.toTitleCase()}',
                                style: regularText.copyWith(
                                  color: Colors.grey.shade900,
                                ),
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
              const SizedBox(width: 8.0),
              ClipRRect(
                borderRadius: BorderRadius.circular(12.0),
                child: Container(
                  padding: const EdgeInsets.all(4.0),
                  color: Colors.grey.shade200,
                  child: Stack(
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 150),
                        transitionBuilder:
                            (Widget child, Animation<double> animation) {
                          return SlideTransition(
                            position: Tween<Offset>(
                              begin: weatherProv.isCelsius
                                  ? const Offset(1.0, 0.0)
                                  : const Offset(-1.0, 0.0),
                              end: const Offset(0.0, 0.0),
                            ).animate(animation),
                            child: child,
                          );
                        },
                        child: weatherProv.isCelsius
                            ? GestureDetector(
                                key: const ValueKey<int>(0),
                                child: Row(
                                  children: [
                                    Container(
                                      height: boxHeight,
                                      width: boxWidth,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        borderRadius:
                                            BorderRadius.circular(8.0),
                                        color: weatherProv.isLoading
                                            ? Colors.grey
                                            : primary,
                                      ),
                                    ),
                                    Container(
                                      height: boxHeight,
                                      width: boxWidth,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        borderRadius:
                                            BorderRadius.circular(8.0),
                                        color: Colors.grey.shade200,
                                      ),
                                    ),
                                  ],
                                ),
                                onTap: () => weatherProv.isLoading
                                    ? null
                                    : weatherProv.switchTempUnit(),
                              )
                            : GestureDetector(
                                key: const ValueKey<int>(1),
                                child: Row(
                                  children: [
                                    Container(
                                      height: boxHeight,
                                      width: boxWidth,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        borderRadius:
                                            BorderRadius.circular(8.0),
                                        color: Colors.grey.shade200,
                                      ),
                                    ),
                                    Container(
                                      height: boxHeight,
                                      width: boxWidth,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        borderRadius:
                                            BorderRadius.circular(8.0),
                                        color: weatherProv.isLoading
                                            ? Colors.grey
                                            : primary,
                                      ),
                                    ),
                                  ],
                                ),
                                onTap: () => weatherProv.switchTempUnit(),
                              ),
                      ),
                      IgnorePointer(
                        child: Row(
                          children: [
                            Container(
                              height: boxHeight,
                              width: boxWidth,
                              alignment: Alignment.center,
                              child: Text(
                                '°C',
                                style: semiboldText.copyWith(
                                  fontSize: 18,
                                  color: weatherProv.isCelsius
                                      ? Colors.white
                                      : Colors.grey.shade600,
                                ),
                              ),
                            ),
                            Container(
                              height: boxHeight,
                              width: boxWidth,
                              alignment: Alignment.center,
                              child: Text(
                                '°F',
                                style: semiboldText.copyWith(
                                  fontSize: 18,
                                  color: weatherProv.isCelsius
                                      ? Colors.grey.shade600
                                      : Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              )
            ],
          ),
        );
      },
    );
  }
}
