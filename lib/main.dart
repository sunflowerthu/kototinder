import 'package:material_ui/material_ui.dart';

import 'cat_api.dart';

void main() => runApp(KototinderApp(api: CatApi()));

class KototinderApp extends StatelessWidget {
  const KototinderApp({super.key, required this.api});

  final CatApi api;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Кототиндер',
    theme: ThemeData(colorSchemeSeed: const Color(0xff9a412b)),
    home: DiscoveryScreen(api: api),
  );
}

class DiscoveryScreen extends StatefulWidget {
  const DiscoveryScreen({super.key, required this.api});

  final CatApi api;

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen> {
  Cat? _cat;
  MemoryImage? _photo;
  String? _error;
  int _likes = 0;
  bool _loading = false;
  double _drag = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loading && _cat == null && _error == null) _loadCat();
  }

  @override
  void dispose() {
    widget.api.close();
    super.dispose();
  }

  Future<void> _loadCat() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
      _cat = null;
      _photo = null;
      _drag = 0;
    });

    try {
      final cat = await widget.api.nextCat();
      if (!mounted) return;
      final photo = MemoryImage(cat.photo);
      var imageFailed = false;
      await precacheImage(
        photo,
        context,
        onError: (error, stackTrace) => imageFailed = true,
      );
      if (!mounted) return;
      if (imageFailed) {
        throw const CatApiException('Не удалось открыть фотографию.');
      }
      setState(() {
        _cat = cat;
        _photo = photo;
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

  void _react({required bool like}) {
    if (_loading || _cat == null) return;
    if (like) setState(() => _likes++);
    _loadCat();
  }

  void _openDetails(Cat cat, MemoryImage photo) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CatDetails(breed: cat.breed, photo: photo),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cat = _cat;
    final photo = _photo;
    final ready = cat != null && photo != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Кототиндер'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('Лайки: $_likes'),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewport) => Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: ((viewport.maxHeight - 108) * 0.8)
                      .clamp(200.0, 440.0)
                      .toDouble(),
                ),
                child: Column(
                  children: [
                    AspectRatio(
                      aspectRatio: 0.8,
                      child: Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: ready
                            ? GestureDetector(
                                onTap: () => _openDetails(cat, photo),
                                onHorizontalDragUpdate: (event) {
                                  setState(() => _drag += event.delta.dx);
                                },
                                onHorizontalDragCancel: () {
                                  setState(() => _drag = 0);
                                },
                                onHorizontalDragEnd: (event) {
                                  final distance = _drag;
                                  if (distance.abs() >= 55) {
                                    _react(like: distance > 0);
                                  } else {
                                    setState(() => _drag = 0);
                                  }
                                },
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Image(image: photo, fit: BoxFit.cover),
                                    Align(
                                      alignment: Alignment.bottomCenter,
                                      child: ColoredBox(
                                        color: const Color(0xe6201410),
                                        child: Padding(
                                          padding: const EdgeInsets.all(16),
                                          child: SizedBox(
                                            width: double.infinity,
                                            child: Text(
                                              cat.breed.name,
                                              style: const TextStyle(
                                                fontSize: 24,
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (_drag.abs() > 12)
                                      Center(
                                        child: Chip(
                                          label: Text(
                                            _drag > 0 ? 'Лайк' : 'Пропуск',
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              )
                            : _error != null
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _error!,
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 12),
                                      FilledButton(
                                        onPressed: _loadCat,
                                        child: const Text('Повторить'),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : const Center(child: CircularProgressIndicator()),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: ready ? () => _react(like: false) : null,
                          icon: const Icon(Icons.close),
                          label: const Text('Пропуск'),
                        ),
                        FilledButton.icon(
                          onPressed: ready ? () => _react(like: true) : null,
                          icon: const Icon(Icons.favorite),
                          label: const Text('Лайк'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CatDetails extends StatelessWidget {
  const CatDetails({super.key, required this.breed, required this.photo});

  final Breed breed;
  final MemoryImage photo;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(breed.name)),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Image(image: photo, height: 300, fit: BoxFit.contain),
          const SizedBox(height: 16),
          Text(breed.name, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(breed.description ?? 'Описание породы недоступно.'),
          const SizedBox(height: 8),
          for (final trait in breed.traits.entries)
            if (trait.value != null)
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
