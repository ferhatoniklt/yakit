import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:google_mobile_ads/google_mobile_ads.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await MobileAds.instance.initialize();
  runApp(const CarRefulApp());
}

/// 🚗 Car Reful — Yakıt Maliyet Hesaplayıcı (CarQuery + AdMob)
/// - M3 arayüz, responsive
/// - Yıl > Marka > Model (CarQuery API)
/// - Model seçilince tüketim + yakıt türü otomatik
/// - HESAPLA → araba animasyonu + rewarded interstitial
/// - Altta banner + footer (created: oniklotho)
class CarRefulApp extends StatelessWidget {
  const CarRefulApp({super.key});
  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF0EA5E9);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Car Reful',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          filled: true,
          fillColor: Color(0xFFF7FAFC),
          isDense: true,
        ),
      ),
      home: const FuelCalculatorScreen(),
    );
  }
}

class FuelCalculatorScreen extends StatefulWidget {
  const FuelCalculatorScreen({super.key});
  @override
  State<FuelCalculatorScreen> createState() => _FuelCalculatorScreenState();
}

class _FuelCalculatorScreenState extends State<FuelCalculatorScreen>
    with SingleTickerProviderStateMixin {
  // --- Controllers
  final _fuelPriceCtrl = TextEditingController(text: '45');
  final _cityConsCtrl = TextEditingController(text: '9.0');
  final _hwyConsCtrl = TextEditingController(text: '6.5');
  final _distanceCtrl = TextEditingController(text: '50');
  final _monthlyKmCtrl = TextEditingController(text: '1000');

  double _cityShare = 0.6; // 0..1
  double _correctionPct = 0.0; // -0.15..+0.30
  FuelType _fuelType = FuelType.gasoline;

  // --- CarQuery seçimleri
  int? _year;
  bool _loadingYears = false, _loadingMakes = false, _loadingModels = false, _loadingTrims = false;
  List<int> _years = [];
  Make? _make;
  List<Make> _makes = [];
  Model? _model;
  List<Model> _models = [];

  // --- Animasyon
  late final AnimationController _carAnim;
  late final Animation<double> _carMove;

  // --- Ads
  BannerAd? _bannerAd;
  bool _isBannerReady = false;
  RewardedInterstitialAd? _rewardedInterstitial;

  bool _showResults = false;
  FuelResult? _result;

  @override
  void initState() {
    super.initState();
    _carAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
    _carMove = CurvedAnimation(parent: _carAnim, curve: Curves.easeInOutCubic);
    _bootstrapYears();
    _loadBanner();
    _loadRewardedInterstitial();
  }

  @override
  void dispose() {
    _fuelPriceCtrl.dispose();
    _cityConsCtrl.dispose();
    _hwyConsCtrl.dispose();
    _distanceCtrl.dispose();
    _monthlyKmCtrl.dispose();
    _carAnim.dispose();
    _bannerAd?.dispose();
    _rewardedInterstitial?.dispose();
    super.dispose();
  }

  // --- Ads helpers
  void _loadBanner() {
    _bannerAd = BannerAd(
      adUnitId: AdIds.bannerUnitId,
      request: const AdRequest(),
      size: AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (ad) { if (mounted) setState(() { _isBannerReady = true; }); },
        onAdFailedToLoad: (ad, error) { ad.dispose(); if (mounted) setState(() { _isBannerReady = false; }); },
      ),
    )..load();
  }

  void _loadRewardedInterstitial() {
    RewardedInterstitialAd.load(
      adUnitId: AdIds.rewardedInterstitialUnitId,
      request: const AdRequest(),
      rewardedInterstitialAdLoadCallback: RewardedInterstitialAdLoadCallback(
        onAdLoaded: (ad) { _rewardedInterstitial = ad; },
        onAdFailedToLoad: (error) { _rewardedInterstitial = null; },
      ),
    );
  }

  // --- CarQuery akışı
  Future<void> _bootstrapYears() async {
    setState(() => _loadingYears = true);
    try {
      final yr = await CarQueryService.getYears();
      final list = [for (int y = yr.max; y >= math.max(yr.max - 24, yr.min); y--) y];
      setState(() { _years = list; _year = list.first; });
      await _loadMakes();
    } catch (e) {
      _snack('Yıl verisi alınamadı. İnternetini kontrol et.');
      final now = DateTime.now().year;
      setState(() { _years = [for (int y = now; y > now - 10; y--) y]; _year = _years.first; });
      await _loadMakes();
    } finally {
      setState(() => _loadingYears = false);
    }
  }

  Future<void> _loadMakes() async {
    if (_year == null) return;
    setState(() { _loadingMakes = true; _make = null; _model = null; _models = []; });
    try {
      _makes = await CarQueryService.getMakes(year: _year!);
    } catch (e) {
      _snack('Markalar alınamadı.');
      _makes = [];
    } finally {
      setState(() => _loadingMakes = false);
    }
  }

  Future<void> _loadModels() async {
    if (_make == null) return;
    setState(() { _loadingModels = true; _model = null; });
    try {
      _models = await CarQueryService.getModels(makeId: _make!.id, year: _year);
    } catch (e) {
      _snack('Modeller alınamadı.');
      _models = [];
    } finally {
      setState(() => _loadingModels = false);
    }
  }

  Future<void> _applyBestTrim() async {
    if (_make == null || _model == null) return;
    setState(() => _loadingTrims = true);
    try {
      final trims = await CarQueryService.getTrims(makeId: _make!.id, modelName: _model!.name, year: _year);
      if (trims.isNotEmpty) {
        final t = trims.first;
        setState(() {
          _fuelType = FuelTypeX.fromLabel(t.fuelTypeLabel);
          if (t.cityLper100 != null) _cityConsCtrl.text = _num(t.cityLper100!);
          if (t.hwyLper100 != null) _hwyConsCtrl.text = _num(t.hwyLper100!);
        });
      }
    } catch (e) {
      _snack('Teknik özellikler alınamadı (trim). Elle girebilirsin.');
    } finally {
      setState(() => _loadingTrims = false);
    }
  }

  void _calculate() {
    // Rewarded interstitial göster (hazırsa)
    if (_rewardedInterstitial != null) {
      _rewardedInterstitial!.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (ad) { ad.dispose(); _loadRewardedInterstitial(); },
        onAdFailedToShowFullScreenContent: (ad, error) { ad.dispose(); _loadRewardedInterstitial(); },
      );
      _rewardedInterstitial!.show(onUserEarnedReward: (AdWithoutView ad, RewardItem reward) {});
      _rewardedInterstitial = null;
    }

    final p = double.tryParse(_fuelPriceCtrl.text.replaceAll(',', '.'));
    final city = double.tryParse(_cityConsCtrl.text.replaceAll(',', '.'));
    final hwy = double.tryParse(_hwyConsCtrl.text.replaceAll(',', '.'));
    final dist = double.tryParse(_distanceCtrl.text.replaceAll(',', '.'));
    final mon = double.tryParse(_monthlyKmCtrl.text.replaceAll(',', '.'));

    if ([p, city, hwy, dist, mon].any((e) => e == null || e!.isNaN || e! < 0)) {
      _snack('Lütfen tüm alanları doğru ve pozitif girin.');
      return;
    }

    final inputs = FuelInputs(
      fuelType: _fuelType,
      fuelPriceTLperL: p!,
      cityLper100: city!,
      hwyLper100: hwy!,
      cityShare: _cityShare,
      correctionPct: _correctionPct,
      distanceKm: dist!,
      monthlyKm: mon!,
    );

    final r = FuelCalculator.compute(inputs);
    setState(() { _result = r; _showResults = true; });
    _carAnim.forward(from: 0);
  }

  void _snack(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Yakıt Maliyeti Hesaplayıcı')),
      body: LayoutBuilder(
        builder: (context, c) {
          final wide = c.maxWidth >= 980;
          final inputsPane = _InputsArea(
            years: _years,
            year: _year,
            onYearChanged: (y) async { setState(() => _year = y); await _loadMakes(); },
            loadingYears: _loadingYears,
            makes: _makes,
            make: _make,
            onMakeChanged: (m) async { setState(() => _make = m); await _loadModels(); },
            loadingMakes: _loadingMakes,
            models: _models,
            model: _model,
            onModelChanged: (m) async { setState(() => _model = m); await _applyBestTrim(); },
            loadingModels: _loadingModels,
            loadingTrims: _loadingTrims,
            fuelType: _fuelType,
            onFuelTypeChanged: (v) => setState(() => _fuelType = v),
            fuelPriceCtrl: _fuelPriceCtrl,
            cityConsCtrl: _cityConsCtrl,
            hwyConsCtrl: _hwyConsCtrl,
            distanceCtrl: _distanceCtrl,
            monthlyKmCtrl: _monthlyKmCtrl,
            cityShare: _cityShare,
            onCityShareChanged: (v) => setState(() => _cityShare = v),
            correctionPct: _correctionPct,
            onCorrectionChanged: (v) => setState(() => _correctionPct = v),
            onCalculate: _calculate,
            carMove: _carMove,
          );

          final resultsPane = _showResults && _result != null
              ? _ResultsPanel(result: _result!)
              : const _EmptyResults();

          if (wide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 5,
                  child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: inputsPane),
                ),
                const VerticalDivider(width: 0),
                Expanded(
                  flex: 5,
                  child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: resultsPane),
                ),
              ],
            );
          } else {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  inputsPane,
                  const SizedBox(height: 8),
                  const Divider(height: 0),
                  const SizedBox(height: 8),
                  resultsPane,
                ],
              ),
            );
          }
        },
      ),
      bottomNavigationBar: _BottomBar(bannerAd: _bannerAd, isBannerReady: _isBannerReady),
    );
  }
}

// === INPUT ALANI ===
class _InputsArea extends StatelessWidget {
  const _InputsArea({
    required this.years,
    required this.year,
    required this.onYearChanged,
    required this.loadingYears,
    required this.makes,
    required this.make,
    required this.onMakeChanged,
    required this.loadingMakes,
    required this.models,
    required this.model,
    required this.onModelChanged,
    required this.loadingModels,
    required this.loadingTrims,
    required this.fuelType,
    required this.onFuelTypeChanged,
    required this.fuelPriceCtrl,
    required this.cityConsCtrl,
    required this.hwyConsCtrl,
    required this.distanceCtrl,
    required this.monthlyKmCtrl,
    required this.cityShare,
    required this.onCityShareChanged,
    required this.correctionPct,
    required this.onCorrectionChanged,
    required this.onCalculate,
    required this.carMove,
  });

  final List<int> years; final int? year; final ValueChanged<int?> onYearChanged; final bool loadingYears;
  final List<Make> makes; final Make? make; final ValueChanged<Make?> onMakeChanged; final bool loadingMakes;
  final List<Model> models; final Model? model; final ValueChanged<Model?> onModelChanged; final bool loadingModels; final bool loadingTrims;
  final FuelType fuelType; final ValueChanged<FuelType> onFuelTypeChanged;
  final TextEditingController fuelPriceCtrl, cityConsCtrl, hwyConsCtrl, distanceCtrl, monthlyKmCtrl;
  final double cityShare; final ValueChanged<double> onCityShareChanged; final double correctionPct; final ValueChanged<double> onCorrectionChanged;
  final VoidCallback onCalculate; final Animation<double> carMove;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 12, runSpacing: 12,
              children: [
                SizedBox(
                  width: 220,
                  child: DropdownButtonFormField<int>(
                    value: year,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Yıl',
                      suffixIcon: loadingYears ? const Padding(padding: EdgeInsets.all(8), child: SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))) : null,
                    ),
                    items: years.map((y) => DropdownMenuItem(value: y, child: Text('$y'))).toList(),
                    onChanged: loadingYears ? null : onYearChanged,
                  ),
                ),
                SizedBox(
                  width: 280,
                  child: DropdownButtonFormField<Make>(
                    value: make,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Marka',
                      suffixIcon: loadingMakes ? const Padding(padding: EdgeInsets.all(8), child: SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))) : null,
                    ),
                    items: makes.map((m) => DropdownMenuItem(value: m, child: Text(m.display))).toList(),
                    onChanged: loadingMakes ? null : onMakeChanged,
                  ),
                ),
                SizedBox(
                  width: 320,
                  child: DropdownButtonFormField<Model>(
                    value: model,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Model',
                      suffixIcon: (loadingModels || loadingTrims) ? const Padding(padding: EdgeInsets.all(8), child: SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))) : null,
                    ),
                    items: models.map((m) => DropdownMenuItem(value: m, child: Text(m.name))).toList(),
                    onChanged: (loadingModels || loadingTrims) ? null : onModelChanged,
                  ),
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: 260,
                      child: DropdownButtonFormField<FuelType>(
                        value: fuelType,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Yakıt Türü'),
                        items: FuelType.values.map((e) => DropdownMenuItem(value: e, child: Text(e.label))).toList(),
                        onChanged: (v) => v != null ? onFuelTypeChanged(v) : null,
                      ),
                    ),
                    SizedBox(
                      width: 260,
                      child: TextFormField(
                        controller: fuelPriceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Yakıt Fiyatı (TL/L)', prefixIcon: Icon(Icons.local_gas_station_outlined)),
                      ),
                    ),
                    SizedBox(
                      width: 260,
                      child: TextFormField(
                        controller: cityConsCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Şehir içi (L/100km)'),
                      ),
                    ),
                    SizedBox(
                      width: 260,
                      child: TextFormField(
                        controller: hwyConsCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Şehir dışı (L/100km)'),
                      ),
                    ),
                    SizedBox(
                      width: 260,
                      child: TextFormField(
                        controller: distanceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Yol (km)', prefixIcon: Icon(Icons.social_distance)),
                      ),
                    ),
                    SizedBox(
                      width: 260,
                      child: TextFormField(
                        controller: monthlyKmCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Aylık km', prefixIcon: Icon(Icons.calendar_today_outlined)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('Sürüş profili: şehir içi oranı (%${(_clamp01(cityShare) * 100).round()})'),
                Slider(value: _clamp01(cityShare), onChanged: onCityShareChanged, min: 0, max: 1, divisions: 20, label: '%${(cityShare * 100).round()}'),
                const SizedBox(height: 8),
                Text('Genel düzeltme: ${(correctionPct * 100).toStringAsFixed(0)}%'),
                Slider(value: correctionPct.clamp(-0.15, 0.30), onChanged: onCorrectionChanged, min: -0.15, max: 0.30, divisions: 45, label: '${(correctionPct * 100).toStringAsFixed(0)}%'),
                const SizedBox(height: 8),
                const Text('İpucu: +%8 klima, +%3/100kg yük, +%2 düşük lastik, +%5 yoğun trafik gibi etkileri toplayıp düzeltmeye yaz.', style: TextStyle(fontSize: 12, color: Colors.black54)),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(onPressed: onCalculate, icon: const Icon(Icons.calculate_outlined), label: const Text('HESAPLA')),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _RoadAnimation(move: carMove),
        const SizedBox(height: 8),
        const _Legend(),
      ],
    );
  }
}

class _RoadAnimation extends StatelessWidget {
  const _RoadAnimation({required this.move});
  final Animation<double> move;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 120,
      child: LayoutBuilder(builder: (context, c) {
        return Container(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Stack(children: [
            Positioned.fill(child: CustomPaint(painter: _RoadPainter(scheme))),
            AnimatedBuilder(
              animation: move,
              builder: (context, _) {
                final trackW = c.maxWidth - 96; // 48 icon + kenarlar
                final dx = 24.0 + (move.value * (trackW <= 0 ? 0 : trackW));
                return Positioned(
                  left: dx,
                  bottom: 18,
                  child: Transform.rotate(
                    angle: math.sin(move.value * math.pi) * 0.03,
                    child: Icon(Icons.directions_car_rounded, size: 48, color: scheme.primary),
                  ),
                );
              },
            ),
          ]),
        );
      }),
    );
  }
}

class _RoadPainter extends CustomPainter {
  _RoadPainter(this.scheme);
  final ColorScheme scheme;
  @override
  void paint(Canvas canvas, Size size) {
    final road = Paint()..color = scheme.surface..style = PaintingStyle.fill;
    final dash = Paint()..color = scheme.onSurfaceVariant..strokeWidth = 4..strokeCap = StrokeCap.round;
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(8, size.height / 2 - 20, size.width - 16, 40), const Radius.circular(12));
    canvas.drawRRect(r, road);
    const gap = 24.0;
    for (double x = 24; x < size.width - 24; x += gap * 2) {
      canvas.drawLine(Offset(x, size.height / 2), Offset(x + gap, size.height / 2), dash);
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Legend extends StatelessWidget {
  const _Legend();
  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 4.0),
      child: Text(
        'Formüller:\nEtkin tüketim = (Şehir*oran + Ş.Dışı*(1-oran)) * (1 + düzeltme)\nMaliyet/km = (Etkin/100) * Fiyat(TL/L)\nSeyahat maliyeti = km * Maliyet/km\nYakıt litre = km * Etkin / 100',
        style: TextStyle(fontSize: 12, color: Colors.black54),
      ),
    );
  }
}

class _EmptyResults extends StatelessWidget {
  const _EmptyResults();
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.all(24.0),
        child: Text('Detaylı rapor için "HESAPLA" butonunu kullanın.', textAlign: TextAlign.center),
      );
}

class _ResultsPanel extends StatelessWidget {
  const _ResultsPanel({required this.result});
  final FuelResult result;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Özet', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _MetricCard(icon: Icons.speed, title: 'Etkin tüketim', value: '${result.effectiveLper100.toStringAsFixed(2)} L/100km'),
              _MetricCard(icon: Icons.payments_outlined, title: 'Maliyet/km', value: '₺ ${result.costPerKmTL.toStringAsFixed(2)}'),
              _MetricCard(icon: Icons.local_gas_station_outlined, title: 'Seyahat litre', value: '${result.tripLiters.toStringAsFixed(2)} L'),
              _MetricCard(icon: Icons.route, title: 'Seyahat maliyeti', value: '₺ ${result.tripCostTL.toStringAsFixed(2)}'),
              _MetricCard(icon: Icons.calendar_month_outlined, title: 'Aylık maliyet', value: '₺ ${result.monthlyCostTL.toStringAsFixed(0)}'),
              _MetricCard(icon: Icons.factory_outlined, title: 'Tahmini CO₂', value: '${result.tripCO2kg.toStringAsFixed(1)} kg'),
            ],
          ),
          const SizedBox(height: 16),
          Text('Rapor (detay)', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: DefaultTextStyle(
                style: Theme.of(context).textTheme.bodyMedium!,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _row('Yakıt türü', result.inputs.fuelType.label),
                    _row('Yakıt fiyatı', '₺ ${_fmt(result.inputs.fuelPriceTLperL)} / L'),
                    _row('Şehir içi tüketim', '${_fmt(result.inputs.cityLper100)} L/100km'),
                    _row('Şehir dışı tüketim', '${_fmt(result.inputs.hwyLper100)} L/100km'),
                    _row('Şehir oranı', '%${(result.inputs.cityShare * 100).round()}'),
                    _row('Genel düzeltme', '${(result.inputs.correctionPct * 100).toStringAsFixed(0)}%'),
                    const Divider(),
                    _row('Etkin tüketim', '${_fmt(result.effectiveLper100)} L/100km'),
                    _row('Maliyet / km', '₺ ${_fmt(result.costPerKmTL)}'),
                    _row('Seyahat mesafesi', '${_fmt(result.inputs.distanceKm)} km'),
                    _row('Seyahat yakıtı', '${_fmt(result.tripLiters)} L'),
                    _row('Seyahat maliyeti', '₺ ${_fmt(result.tripCostTL)}'),
                    _row('Aylık km', '${_fmt(result.inputs.monthlyKm)}'),
                    _row('Aylık maliyet', '₺ ${_fmt(result.monthlyCostTL)}'),
                    _row('Tahmini CO₂ (seyahat)', '${_fmt(result.tripCO2kg)} kg'),
                    const SizedBox(height: 6),
                    Text('CO₂ katsayıları (yaklaşık): Benzin 2.31 kg/L, Dizel 2.68 kg/L, LPG 1.51 kg/L.',
                        style: Theme.of(context).textTheme.bodySmall!.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [Expanded(child: Text(a)), const SizedBox(width: 8), Flexible(child: Text(b, textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)))]),
      );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.icon, required this.title, required this.value});
  final IconData icon; final String title; final String value;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 220, maxWidth: 360),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Container(height: 44, width: 44, decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: cs.onPrimaryContainer)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 13, color: Colors.black54)),
              const SizedBox(height: 4),
              Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ])),
          ]),
        ),
      ),
    );
  }
}

// === Hesaplama ===

enum FuelType { gasoline, diesel, lpg }

extension FuelTypeX on FuelType {
  String get label => switch (this) { FuelType.gasoline => 'Benzin', FuelType.diesel => 'Dizel', FuelType.lpg => 'LPG' };
  double get co2KgPerLiter => switch (this) { FuelType.gasoline => 2.31, FuelType.diesel => 2.68, FuelType.lpg => 1.51 };
  static FuelType fromLabel(String s) {
    final t = s.toLowerCase();
    if (t.contains('diesel') || t.contains('dizel')) return FuelType.diesel;
    if (t.contains('lpg') || t.contains('autogas') || t.contains('gaz')) return FuelType.lpg;
    return FuelType.gasoline;
  }
}

class FuelInputs {
  final FuelType fuelType; final double fuelPriceTLperL; final double cityLper100; final double hwyLper100; final double cityShare; final double correctionPct; final double distanceKm; final double monthlyKm;
  const FuelInputs({required this.fuelType, required this.fuelPriceTLperL, required this.cityLper100, required this.hwyLper100, required this.cityShare, required this.correctionPct, required this.distanceKm, required this.monthlyKm});
}

class FuelResult {
  final FuelInputs inputs; final double effectiveLper100; final double costPerKmTL; final double tripLiters; final double tripCostTL; final double monthlyCostTL; final double tripCO2kg;
  const FuelResult({required this.inputs, required this.effectiveLper100, required this.costPerKmTL, required this.tripLiters, required this.tripCostTL, required this.monthlyCostTL, required this.tripCO2kg});
}

class FuelCalculator {
  static FuelResult compute(FuelInputs i) {
    final cityShare = _clamp01(i.cityShare);
    final mix = i.cityLper100 * cityShare + i.hwyLper100 * (1 - cityShare);
    final effective = mix * (1 + i.correctionPct);
    final costPerKm = (effective / 100.0) * i.fuelPriceTLperL;
    final tripLiters = i.distanceKm * effective / 100.0;
    final tripCost = i.distanceKm * costPerKm;
    final monthlyCost = i.monthlyKm * costPerKm;
    final co2 = tripLiters * i.fuelType.co2KgPerLiter;
    return FuelResult(inputs: i, effectiveLper100: effective, costPerKmTL: costPerKm, tripLiters: tripLiters, tripCostTL: tripCost, monthlyCostTL: monthlyCost, tripCO2kg: co2);
  }
}

// === CarQuery MODELLERİ & SERVİS ===
class Make { final String id; final String display; Make({required this.id, required this.display}); }
class Model { final String name; final String makeId; Model({required this.name, required this.makeId}); }
class TrimData { final String fuelTypeLabel; final double? cityLper100; final double? hwyLper100; TrimData({required this.fuelTypeLabel, this.cityLper100, this.hwyLper100}); }
class YearRange { final int min; final int max; YearRange(this.min, this.max); }

class CarQueryService {
  static const _base = 'https://www.carqueryapi.com/api/0.3/';

  static Future<YearRange> getYears() async {
    final uri = Uri.parse('$_base?callback=?&cmd=getYears');
    final body = await _getText(uri);
    final json = _decodeJsonp(body);
    final years = json['Years'] as Map<String, dynamic>;
    final min = int.parse(years['min_year']);
    final max = int.parse(years['max_year']);
    return YearRange(min, max);
  }

  static Future<List<Make>> getMakes({required int year}) async {
    final uri = Uri.parse('$_base?callback=?&cmd=getMakes&year=$year');
    final body = await _getText(uri);
    final json = _decodeJsonp(body);
    final list = (json['Makes'] as List).cast<Map<String, dynamic>>();
    list.sort((a, b) => (a['make_display'] as String).compareTo(b['make_display'] as String));
    return list.map((m) => Make(id: m['make_id'], display: m['make_display'])).toList();
  }

  static Future<List<Model>> getModels({required String makeId, int? year}) async {
    final y = year != null ? '&year=$year' : '';
    final uri = Uri.parse('$_base?callback=?&cmd=getModels&make=$makeId$y');
    final body = await _getText(uri);
    final json = _decodeJsonp(body);
    final list = (json['Models'] as List).cast<Map<String, dynamic>>();
    final models = list.map((m) => Model(name: m['model_name'], makeId: m['model_make_id'])).toList();
    models.sort((a, b) => a.name.compareTo(b.name));
    return models;
  }

  static Future<List<TrimData>> getTrims({required String makeId, required String modelName, int? year}) async {
    final params = <String, String>{'cmd': 'getTrims', 'make': makeId, 'model': modelName, 'full_results': '1'};
    if (year != null) params['year'] = '$year';
    final qs = params.entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&');
    final uri = Uri.parse('$_base?callback=?&$qs');
    final body = await _getText(uri);
    final json = _decodeJsonp(body);
    final list = (json['Trims'] as List).cast<Map<String, dynamic>>();
    double? toD(v) { if (v == null || (v is String && v.isEmpty)) return null; return double.tryParse(v.toString()); }
    return list.map((t) => TrimData(
      fuelTypeLabel: (t['model_engine_fuel'] as String? ?? 'Gasoline'),
      cityLper100: toD(t['model_lkm_city']),
      hwyLper100: toD(t['model_lkm_hwy']),
    )).where((e) => e.cityLper100 != null || e.hwyLper100 != null).toList();
  }

  static Future<String> _getText(Uri uri) async {
    final res = await http.get(uri, headers: const {'Accept': 'application/json'}).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return res.body;
  }

  static Map<String, dynamic> _decodeJsonp(String body) {
    final start = body.indexOf('{');
    final end = body.lastIndexOf('}');
    final jsonStr = (start >= 0 && end > start) ? body.substring(start, end + 1) : body;
    return json.decode(jsonStr) as Map<String, dynamic>;
  }
}

// === Bottom bar (banner + footer) ===
class _BottomBar extends StatelessWidget {
  const _BottomBar({super.key, required this.bannerAd, required this.isBannerReady});
  final BannerAd? bannerAd;
  final bool isBannerReady;
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isBannerReady && bannerAd != null)
            SizedBox(
              height: bannerAd!.size.height.toDouble(),
              child: Center(child: AdWidget(ad: bannerAd!)),
            ),
          const _AppFooter(),
        ],
      ),
    );
  }
}

class _AppFooter extends StatelessWidget {
  const _AppFooter();
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(color: cs.surface, border: Border(top: BorderSide(color: cs.outlineVariant))),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/oniklotho_logo.png', height: 20, fit: BoxFit.contain,
              errorBuilder: (c, e, s) => Icon(Icons.person, size: 20, color: cs.primary),),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text('created: oniklotho', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant),),
          ),
        ],
      ),
    );
  }
}

// === Yardımcılar ===
double _clamp01(double v) => v.clamp(0.0, 1.0);
String _fmt(num v) { if (v.abs() >= 100) return v.toStringAsFixed(0); if (v.abs() >= 10) return v.toStringAsFixed(1); return v.toStringAsFixed(2); }
String _num(num v) { return v.toStringAsFixed(v.abs() >= 10 ? 1 : 2); }

class AdIds {
  // Oniklotho'nun gerçek AdMob birimleri (Android)
  static String get bannerUnitId => Platform.isAndroid
      ? 'ca-app-pub-4870041250013322/1150669171' // Banner (Android)
      : 'ca-app-pub-3940256099942544/2934735716'; // iOS test banner (iOS ID gönderirsen güncelleriz)

  static String get rewardedInterstitialUnitId => Platform.isAndroid
      ? 'ca-app-pub-4870041250013322/3163083832' // Ödüllü geçiş (Android)
      : 'ca-app-pub-3940256099942544/6978759866'; // iOS test rewarded interstitial
}
