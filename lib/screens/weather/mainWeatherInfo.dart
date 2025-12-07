import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:vigilantvoyage/screens/weather/extensions.dart';
import 'package:vigilantvoyage/screens/weather/utils.dart';
import 'package:vigilantvoyage/screens/weather/weatherProvider.dart';

import 'package:vigilantvoyage/config/constants.dart';
import 'customShimmer.dart';

class MainWeatherInfo extends StatelessWidget {
  const MainWeatherInfo({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<WeatherProvider>(
      builder: (context, weatherProv, _) {
        if (weatherProv.isLoading) {
          return const Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Expanded(
                child: CustomShimmer(
                  height: 148.0,
                  width: 148.0,
                ),
              ),
              SizedBox(width: 16.0),
              CustomShimmer(
                height: 148.0,
                width: 148.0,
              ),
            ],
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 0),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFEEF7FF),
              borderRadius: BorderRadius.circular(10), // Rounded corners
            ),
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.spaceBetween, // Ensures proper spacing
              children: [
                /// Weather Image on the Left
                SizedBox(
                  height: 70.0,
                  width: 80.0,
                  child: Image.asset(
                    getWeatherImage(weatherProv.weather.weatherCategory),
                    fit: BoxFit.cover,
                  ),
                ),

                /// Space between Image & Text (Using Expanded for responsive spacing)
                const Expanded(child: SizedBox()),

                /// Temperature & Description on the Right
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end, // Align text to the right
                  children: [
                    SizedBox(
                      height: 80.0,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            child: Text(
                              weatherProv.isCelsius
                                  ? weatherProv.weather.temp.toStringAsFixed(1)
                                  : weatherProv.weather.temp.toFahrenheit().toStringAsFixed(1),
                              style: boldText.copyWith(fontSize: 85),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 5.0),
                            child: Text(
                              weatherProv.measurementUnit,
                              style: mediumText.copyWith(fontSize: 26),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      weatherProv.weather.description.toTitleCase(),
                      style: lightText.copyWith(fontSize: 16),
                    ),
                  ],
                ),
              ],
            ),
          ),

        );
      },
    );
  }
}
