import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Lets someone without GPS choose their district. Returns true when one was chosen.
Future<bool> pickDistrict(BuildContext context) async {
  final chosen = await showModalBottomSheet<District>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const FractionallySizedBox(heightFactor: 0.9, child: _Districts()),
  );
  if (chosen == null || !context.mounted) return false;
  ProviderScope.containerOf(context).read(locationProvider.notifier).chooseDistrict(chosen);
  return true;
}

class _Districts extends ConsumerStatefulWidget {
  const _Districts();

  @override
  ConsumerState<_Districts> createState() => _DistrictsState();
}

class _DistrictsState extends ConsumerState<_Districts> {
  var _search = '';

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(placesProvider).value?.districts;
    final found = [
      for (final d in all ?? const <District>[])
        if (d.name.toLowerCase().contains(_search.toLowerCase()) || d.tamilName.contains(_search)) d,
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr('Choose your district'), style: context.text.headlineSmall),
          const SizedBox(height: 12),
          TextField(
            decoration: InputDecoration(hintText: tr('Search'), prefixIcon: const Icon(Icons.search_rounded)),
            onChanged: (text) => setState(() => _search = text.trim()),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: all == null
                ? const Center(child: CircularProgressIndicator())
                : found.isEmpty
                ? Center(child: Text(tr('No district with that name')))
                : ListView.separated(
                    itemCount: found.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, i) => ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      title: Text(tr(found[i].name)),
                      trailing: Text(found[i].tamilName.replaceAll(' மாவட்டம்', ''), style: context.text.bodySmall),
                      onTap: () => Navigator.pop(context, found[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
