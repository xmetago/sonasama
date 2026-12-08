import 'package:flutter/material.dart';
import '../utils/country_display_utils.dart';

/// Ülke seçimi için açılır liste sunan, arama destekli widget.
///
/// Kullanım örneği:
///   CountryPicker(),
class CountryPicker extends StatefulWidget {
  const CountryPicker({super.key});

  @override
  State<CountryPicker> createState() => _CountryPickerState();
}

class _CountryPickerState extends State<CountryPicker> {
  String? _selectedCountry;
  final List<String> _countries = [
    'Türkiye', 'Almanya', 'Fransa', // ... Diğer ülkeler eklenebilir
  ];

  /// Ülke seçim modalını açar
  void _openCountryPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => _CountrySearchSheet(
        countries: _countries,
        onSelected: (country) {
          setState(() => _selectedCountry = country);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(_selectedCountry != null
          ? CountryDisplayUtils.getDisplayName(_selectedCountry!)
          : 'Ülke seçiniz'),
      trailing: const Icon(Icons.arrow_drop_down),
      onTap: () => _openCountryPicker(context),
    );
  }
}

class _CountrySearchSheet extends StatefulWidget {
  const _CountrySearchSheet({
    required this.countries,
    required this.onSelected,
  });

  final List<String> countries;
  final ValueChanged<String> onSelected;

  @override
  State<_CountrySearchSheet> createState() => _CountrySearchSheetState();
}

class _CountrySearchSheetState extends State<_CountrySearchSheet> {
  late List<String> _filtered = widget.countries;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              labelText: 'Ülke Ara',
              suffixIcon: IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _filtered = widget.countries);
                },
              ),
            ),
            onChanged: (query) {
              setState(() {
                _filtered = widget.countries
                    .where((country) =>
                        country.toLowerCase().contains(query.toLowerCase()))
                    .toList();
              });
            },
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 300,
            child: ListView.builder(
              itemCount: _filtered.length,
              itemBuilder: (context, index) => ListTile(
                title: Text(
                  CountryDisplayUtils.getDisplayName(_filtered[index]),
                ),
                onTap: () {
                  widget.onSelected(_filtered[index]);
                  Navigator.pop(context);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
