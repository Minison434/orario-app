import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_s9b.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../../preferences/presentation/save_guard.dart';
import '../data/location_providers.dart';
import '../domain/store_location.dart';
import '../domain/user_location.dart';

/// City centres offered when the position is not shared and no address is typed.
const _cities = [
  FoundAddress(label: 'Київ', point: GeoPoint(50.4501, 30.5234)),
  FoundAddress(label: 'Львів', point: GeoPoint(49.8397, 24.0297)),
  FoundAddress(label: 'Одеса', point: GeoPoint(46.4825, 30.7233)),
  FoundAddress(label: 'Дніпро', point: GeoPoint(48.4647, 35.0462)),
  FoundAddress(label: 'Харків', point: GeoPoint(49.9935, 36.2304)),
  FoundAddress(label: 'Вінниця', point: GeoPoint(49.2331, 28.4682)),
  FoundAddress(label: 'Запоріжжя', point: GeoPoint(47.8388, 35.1396)),
  FoundAddress(label: 'Полтава', point: GeoPoint(49.5883, 34.5514)),
];

/// Where the user shops from: GPS button, address search, and what is saved.
class MyLocationScreen extends ConsumerStatefulWidget {
  const MyLocationScreen({super.key});

  @override
  ConsumerState<MyLocationScreen> createState() => _MyLocationScreenState();
}

class _MyLocationScreenState extends ConsumerState<MyLocationScreen> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _gpsMessage;
  String? _message;

  /// Set once the position could not be read: the cities open by themselves.
  bool _gpsFailed = false;
  List<FoundAddress> _results = const [];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _useGps() async {
    setState(() {
      _busy = true;
      _gpsMessage = null;
      _message = null;
    });
    try {
      final saved =
          await trySave(context, () => ref.read(userLocationProvider.notifier).useGps());
      if (saved && mounted && context.canPop()) context.pop();
    } on LocationException catch (e) {
      _gpsMessage = switch (e.problem) {
        LocationProblem.serviceOff => S.locationServiceOff,
        LocationProblem.denied => S.locationDenied,
        LocationProblem.deniedForever => S.locationDeniedForever,
        _ => S.locationFailed,
      };
      _gpsFailed = true;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _search() async {
    final query = cleanAddressQuery(_controller.text);
    if (query == null) {
      setState(() {
        _message = S.addressTooShort;
        _results = const [];
      });
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final found = await ref.read(locationServiceProvider).search(query);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _results = found;
      _message = found.isEmpty ? S.addressNotFound : null;
    });
  }

  Future<void> _choose(FoundAddress address) async {
    final saved = await trySave(
        context, () => ref.read(userLocationProvider.notifier).useAddress(address));
    if (saved && mounted && context.canPop()) context.pop();
  }

  Future<void> _delete() async {
    final messenger = ScaffoldMessenger.of(context);
    final deleted =
        await trySave(context, () => ref.read(userLocationProvider.notifier).clear());
    if (deleted) messenger.showSnackBar(const SnackBar(content: Text(S.dataDeleted)));
  }

  @override
  Widget build(BuildContext context) {
    final place = ref.watch(userLocationProvider);
    final saved = place.value;
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final scheme = theme.colorScheme;
    final muted = text.bodySmall?.copyWith(color: scheme.onSurfaceVariant);

    return OPage(
      title: S.myPlaceTitle,
      children: [
        if (!place.hasValue) ...[
          if (place.hasError)
            Text(SS9b.placeReadFailed, style: text.bodyMedium?.copyWith(color: scheme.error))
          else
            const Skeleton(height: 96, radius: Radii.card),
          const SizedBox(height: Gap.lg),
        ],
        if (saved != null) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.place_rounded, color: scheme.primary),
              const SizedBox(width: Gap.sm),
              Expanded(child: Text(saved.label, style: text.titleMedium)),
            ],
          ),
          const SizedBox(height: Gap.xs),
          Text(
            '${saved.source == LocationSource.gps ? S.sourceGps : S.sourceAddress} · ${S.savedOnDevice}',
            style: muted,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: scheme.error,
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(Icons.delete_rounded, size: 20),
              label: const Text(S.deleteMyData),
              onPressed: _delete,
            ),
          ),
          const SizedBox(height: Gap.xl),
        ],
        FilledButton.icon(
          icon: const Icon(Icons.my_location_rounded, size: 20),
          label: const Text(S.useMyLocation, textAlign: TextAlign.center),
          onPressed: _busy ? null : _useGps,
        ),
        const SizedBox(height: Gap.sm),
        Text(SS9b.locationShort, style: muted),
        if (_gpsMessage != null) ...[
          const SizedBox(height: Gap.md),
          Semantics(
            liveRegion: true,
            child: Text(_gpsMessage!, style: text.bodyMedium?.copyWith(color: scheme.error)),
          ),
        ],
        const SizedBox(height: Gap.xl),
        TextField(
          controller: _controller,
          textInputAction: TextInputAction.search,
          maxLength: 120,
          decoration: InputDecoration(
            hintText: SS9b.addressHint,
            hintMaxLines: 3,
            counterText: '',
            suffixIcon: IconButton(
              tooltip: S.searchAddress,
              icon: const Icon(Icons.search_rounded),
              onPressed: _busy ? null : _search,
            ),
          ),
          onSubmitted: (_) => _busy ? null : _search(),
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: Gap.md),
            child: LinearProgressIndicator(semanticsLabel: S.searching),
          ),
        if (_message != null) ...[
          const SizedBox(height: Gap.md),
          Semantics(
            liveRegion: true,
            child: Text(_message!, style: text.bodyMedium?.copyWith(color: scheme.error)),
          ),
        ],
        for (final r in _results)
          InkWell(
            onTap: () => _choose(r),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.md),
              child: Row(
                children: [
                  const Icon(Icons.place_rounded),
                  const SizedBox(width: Gap.md),
                  Expanded(child: Text(r.label)),
                ],
              ),
            ),
          ),
        const SizedBox(height: Gap.xl),
        ExpansionTile(
          // A new key opens the row once, after a failed position.
          key: PageStorageKey<String>('cities_$_gpsFailed'),
          initiallyExpanded: _gpsFailed,
          title: Text(SS9b.pickCity, style: text.titleMedium),
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: Gap.sm),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          shape: const Border(),
          collapsedShape: const Border(),
          textColor: scheme.onSurface,
          children: [
            Wrap(
              spacing: Gap.sm,
              runSpacing: 0,
              children: [
                for (final city in _cities)
                  ActionChip(label: Text(city.label), onPressed: () => _choose(city)),
              ],
            ),
            const SizedBox(height: Gap.sm),
            Text(SS9b.cityNote, style: muted),
          ],
        ),
        const SizedBox(height: Gap.xl),
        Text(SS9b.addressNote, style: muted),
      ],
    );
  }
}
