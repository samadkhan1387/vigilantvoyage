import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:vigilantvoyage/screens/weather/weatherProvider.dart';
import 'package:vigilantvoyage/config/constants.dart';
import 'customShimmer.dart';

class AdditionalinfoInfo extends StatelessWidget {
  const AdditionalinfoInfo({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<WeatherProvider>(
      builder: (context, weatherProv, _) {
        if (weatherProv.isLoading) {
          return const Center(
            child: CustomShimmer(height: 200.0, width: double.infinity),
          );
        }

        final weather = weatherProv.weather;

        return Column(
          children: [
            /// Weather Details Grid
            Container(
              padding: const EdgeInsets.all(10.0),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF7FF),
                borderRadius: BorderRadius.circular(10.0),
              ),
              child: GridView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2, // Two items per row
                  childAspectRatio: 2, // Adjust for better spacing
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                children: [
                  _buildWeatherDetail(
                    icon: Icons.thermostat,
                    label: "Feels Like",
                    value: "${weather.feelsLike.toStringAsFixed(1)}°",
                  ),
                  _buildWeatherDetail(
                    icon: Icons.water_drop,
                    label: "Humidity",
                    value: "${weather.humidity}%",
                  ),
                  _buildWeatherDetail(
                    icon: Icons.speed,
                    label: "Pressure",
                    value: "${weather.pressure} hPa",
                  ),
                  _buildWeatherDetail(
                    icon: Icons.air,
                    label: "Wind Speed",
                    value: "${weather.windSpeed} m/s",
                  ),
                  _buildWeatherDetail(
                    icon: Icons.visibility,
                    label: "Visibility",
                    value: weatherProv.weather.visibility != null
                        ? "${(weatherProv.weather.visibility / 1000).toStringAsFixed(1)} km"
                        : "N/A",
                  ),
                  _buildWeatherDetail(
                    icon: Icons.cloud,
                    label: "Cloudiness",
                    value: "${weatherProv.weather.cloudiness}%",
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// Helper Widget for Weather Detail
  Widget _buildWeatherDetail({required IconData icon, required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.all(15.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.050),
            blurRadius: 1,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF01c030), size: 25.0),
          const SizedBox(width: 8.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: lightText.copyWith(fontSize: 14.0)),
                Text(value, style: semiboldText.copyWith(fontSize: 16.0)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
