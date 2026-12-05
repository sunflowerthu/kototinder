import 'package:material_ui/material_ui.dart';

import 'cat_api.dart';
import 'load_failure.dart';

class BreedCatalog extends StatefulWidget {
  const BreedCatalog({super.key, required this.api});

  final CatApi api;

  @override
  State<BreedCatalog> createState() => _BreedCatalogState();
}

class _BreedCatalogState extends State<BreedCatalog> {
  List<Breed>? _breeds;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadBreeds();
  }

  Future<void> _loadBreeds() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final breeds = await widget.api.fetchBreeds();
      if (!mounted) return;
      setState(() {
        _breeds = breeds;
        _loading = false;
      });
    } on CatApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    final breeds = _breeds;
    if (error != null) {
      return LoadFailure(message: error, retry: _loadBreeds);
    }
    if (breeds == null) {
      return const Center(
        child: CircularProgressIndicator(semanticsLabel: 'Загрузка пород'),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      itemCount: breeds.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final breed = breeds[index];
        return ListTile(
          title: Text(
            breed.name,
            style: const TextStyle(fontFamily: 'serif', fontSize: 19),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => BreedDetails(breed: breed)),
          ),
        );
      },
    );
  }
}

class BreedDetails extends StatelessWidget {
  const BreedDetails({super.key, required this.breed, this.photo});

  final Breed breed;
  final MemoryImage? photo;

  @override
  Widget build(BuildContext context) {
    final photo = this.photo;
    final availableTraits = breed.traits.entries.where(
      (trait) => trait.value != null,
    );
    final visibleTraits = photo == null
        ? availableTraits.take(4)
        : availableTraits;
    return Scaffold(
      appBar: AppBar(title: Text(breed.name)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (photo != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: ColoredBox(
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  child: Image(
                    image: photo,
                    height: 300,
                    width: double.infinity,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Text(
              breed.name,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontFamily: 'serif', fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(breed.description ?? 'Описание породы недоступно.'),
            const SizedBox(height: 8),
            for (final trait in visibleTraits)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(trait.key),
                subtitle: Text(trait.value!),
              ),
          ],
        ),
      ),
    );
  }
}
