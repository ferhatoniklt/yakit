import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await MobileAds.instance.initialize();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cyberpunk Yakıt Hesaplayıcı',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0D0D0D),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color.fromARGB(255, 255, 255, 255),
          brightness: Brightness.dark,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF1A1A1A),
          labelStyle: const TextStyle(color: Color.fromARGB(255, 255, 255, 255)),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color.fromARGB(255, 255, 255, 255)),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1F1B24),
          foregroundColor: Color.fromARGB(255, 255, 255, 255),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color.fromARGB(255, 255, 255, 255),
            foregroundColor: const Color.fromARGB(255, 0, 0, 0),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        textTheme: const TextTheme(
          bodyMedium: TextStyle(color: Colors.white70),
          bodyLarge: TextStyle(color: Colors.white),
        ),
      ),
      home: const VehicleSelectionPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class VehicleSelectionPage extends StatefulWidget {
  const VehicleSelectionPage({super.key});
  @override
  State<VehicleSelectionPage> createState() => _VehicleSelectionPageState();
}

class _VehicleSelectionPageState extends State<VehicleSelectionPage> {
  List<Map<String, String>> brandMap = [];
  List<String> models = [];
  List<String> years = [];

  // Returns a logo URL for the selected brand, or null if not found
  String? getBrandLogoUrl(String? brand) {
    if (brand == null) return null;
    // Example: Use a public logo API or your own mapping
    // Here, we use Clearbit Logo API for demonstration
    final brandLower = brand.toLowerCase();
    final knownBrands = {
      'ford': 'ford.com',
      'toyota': 'toyota.com',
      'bmw': 'bmw.com',
      'mercedes-benz': 'mercedes-benz.com',
      'audi': 'audi.com',
      'volkswagen': 'volkswagen.com',
      'honda': 'honda.com',
      'hyundai': 'hyundai.com',
      'renault': 'renault.com',
      'fiat': 'fiat.com',
      'peugeot': 'peugeot.com',
      'citroen': 'citroen.com',
      'opel': 'opel.com',
      'nissan': 'nissan.com',
      'kia': 'kia.com',
      'skoda': 'skoda-auto.com',
      'seat': 'seat.com',
      'volvo': 'volvocars.com',
      'suzuki': 'suzuki.com',
      'chevrolet': 'chevrolet.com',
      'mazda': 'mazda.com',
      'mitsubishi': 'mitsubishi-motors.com',
      'subaru': 'subaru.com',
      'dacia': 'dacia.com',
      'jeep': 'jeep.com',
      'mini': 'mini.com',
      'land rover': 'landrover.com',
      'tesla': 'tesla.com',
      'alfa romeo': 'alfaromeo.com',
      'smart': 'smart.com',
      'isuzu': 'isuzu.com',
      'ssangyong': 'smotor.com',
      'chery': 'cheryinternational.com',
      'hummer': 'hummer.com',
      'infiniti': 'infiniti.com',
      'jaguar': 'jaguar.com',
      'maserati': 'maserati.com',
      'porsche': 'porsche.com',
      'samsung': 'samsung.com',
      'saab': 'saab.com',
      'daewoo': 'daewoo.com',
      'cadillac': 'cadillac.com',
      'lexus': 'lexus.com',
      'bentley': 'bentleymotors.com',
      'ferrari': 'ferrari.com',
      'lamborghini': 'lamborghini.com',
      'aston martin': 'astonmartin.com',
      'rolls-royce': 'rolls-roycemotorcars.com',
      'bugatti': 'bugatti.com',
      'mclaren': 'cars.mclaren.com',
      'pagani': 'pagani.com',
      'koenigsegg': 'koenigsegg.com',
    };
    final domain = knownBrands[brandLower];
    if (domain != null) {
      return 'https://logo.clearbit.com/$domain';
    }
    // fallback: try using brand name as domain
    return 'https://logo.clearbit.com/${brandLower.replaceAll(' ', '')}.com';
  }

  Widget buildTextField(String label, TextEditingController controller) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget buildAutocomplete<T extends Object>(
    List<T> options,
    String label,
    TextEditingController controller,
    void Function(T) onSelected,
  ) {
    return Autocomplete<T>(
      optionsBuilder: (TextEditingValue textEditingValue) {
        if (textEditingValue.text == '') {
          return options;
        }
        return options.where((T option) {
          return option.toString().toLowerCase().contains(
            textEditingValue.text.toLowerCase(),
          );
        });
      },
      displayStringForOption: (T option) => option.toString(),
      fieldViewBuilder: (
        context,
        textEditingController,
        focusNode,
        onFieldSubmitted,
      ) {
        controller.text = textEditingController.text;
        return TextField(
          controller: textEditingController,
          focusNode: focusNode,
          decoration: InputDecoration(
            labelText: label,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      },
      onSelected: onSelected,
    );
  }

  String? selectedBrandDisplay;
  String? selectedBrandName;
  String? selectedModel;
  String? selectedYear;

  final kmController = TextEditingController();
  final litreController = TextEditingController();
  final priceController = TextEditingController();
  final brandSearchController = TextEditingController();
  final modelSearchController = TextEditingController();

  String selectedFuelType = 'Benzin';
  final List<String> fuelTypes = ['Benzin', 'Dizel', 'LPG'];

  String result = '';
  List<String> history = [];

  double kmBasinaTL = 0;
  double litreFiyat = 0;
  double litre100Km = 0;
  double karbonEmisyon = 0;
  double? trFuelPrice;
  double? globalAvgFuelPrice;

  final ScrollController _scrollController = ScrollController();

  late BannerAd _bannerAd;
  bool _isBannerAdReady = false;

  RewardedAd? _rewardedAd;

  @override
  void initState() {
    super.initState();
    fetchBrands();
    fetchFuelPrices();
    startAutoScroll();
    generateYears();
    loadHistory();
    loadBannerAd();
    loadRewardedAd();
  }

  Future<void> fetchFuelPrices() async {
    // Dummy implementation: you can replace this with actual API logic
    setState(() {
      trFuelPrice = 40.0; // Example value for Turkey fuel price
      globalAvgFuelPrice = 30.0; // Example value for global average
      litreFiyat = trFuelPrice ?? 0;
    });
  }

  Future<void> fetchBrands() async {
    try {
      final response = await http.get(
        Uri.parse(
          'https://vpic.nhtsa.dot.gov/api/vehicles/getallmakes?format=json',
        ),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List results = data['Results'];
        setState(() {
          brandMap =
              results
                  .map(
                    (e) => {
                      'display': e['Make_Name'].toString(),
                      'name': e['Make_Name'].toString().toLowerCase(),
                    },
                  )
                  .toList();
        });
      }
    } catch (e) {
      debugPrint('Brand fetch error: $e');
    }
  }

  Future<void> fetchModels(String brand) async {
    try {
      final formattedBrand = Uri.encodeComponent(brand.toLowerCase());
      final response = await http.get(
        Uri.parse(
          'https://vpic.nhtsa.dot.gov/api/vehicles/GetModelsForMake/$formattedBrand?format=json',
        ),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List results = data['Results'];
        setState(() {
          models =
              results.map((e) => e['Model_Name'].toString()).toSet().toList();
        });
      }
    } catch (e) {
      debugPrint('Model fetch error: $e');
    }
  }

  void generateYears() {
    final currentYear = DateTime.now().year;
    for (int year = currentYear; year >= 1980; year--) {
      years.add(year.toString());
    }
  }

  void startAutoScroll() {
    Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (_scrollController.hasClients) {
        double maxScroll = _scrollController.position.maxScrollExtent;
        double currentScroll = _scrollController.offset;
        double nextScroll = currentScroll + 1;
        if (nextScroll >= maxScroll) {
          _scrollController.jumpTo(0);
        } else {
          _scrollController.animateTo(
            nextScroll,
            duration: const Duration(milliseconds: 100),
            curve: Curves.linear,
          );
        }
      }
    });
  }

  Future<void> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      history = prefs.getStringList('history') ?? [];
    });
  }

  Future<void> saveHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('history', history);
  }

  Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('history');
    setState(() => history.clear());
  }

  void calculate() {
    double km = double.tryParse(kmController.text) ?? 0;
    double litre = double.tryParse(litreController.text) ?? 0;
    double litrePrice = double.tryParse(priceController.text) ?? 0;

    if (km == 0 || litre == 0 || litrePrice == 0) {
      setState(() => result = 'Lütfen tüm alanları eksiksiz ve doğru giriniz.');
      return;
    }

    double totalPaid = litre * litrePrice;
    double kmPerLitre = litre / km;
    kmBasinaTL = litrePrice * kmPerLitre;
    litre100Km = kmPerLitre * 100;

    // Emisyon katsayısı
    double emissionFactor = 2.31;
    if (selectedFuelType == 'Dizel') emissionFactor = 2.68;
    if (selectedFuelType == 'LPG') emissionFactor = 1.51;
    karbonEmisyon = litre * emissionFactor;

    // km başı maliyeti kuruş ya da TL olarak yaz
    String maliyetGosterimi =
        kmBasinaTL < 1
            ? '${(kmBasinaTL * 100).toStringAsFixed(0)} kuruş'
            : '${kmBasinaTL.toStringAsFixed(2)} TL';

    // Gerçek dışı veri kontrolü
    String? uyariMesaji;
    if (litre / km > 0.25) {
      uyariMesaji =
          "⚠️ Girilen veriler gerçek dışı olabilir.\nLütfen km ve litre değerlerini kontrol edin.\n";
    }

    result =
        '${uyariMesaji ?? ''}'
        'Toplam Ödeme: ${totalPaid.toStringAsFixed(2)} TL\n'
        '1 km başı maliyet: $maliyetGosterimi\n'
        '100 km\'de tüketim: ${litre100Km.toStringAsFixed(1)} L\n'
        'Güncel Litre fiyatı: ${litrePrice.toStringAsFixed(2)} TL\n'
        'Karbon emisyonu: ${karbonEmisyon.toStringAsFixed(2)} kg CO₂\n'
        'Yakıt türü: $selectedFuelType\n'
        'Model Yılı: ${selectedYear ?? "Bilinmiyor"}\n';

    setState(() {
      history.insert(0, result);
    });

    saveHistory();
  }

  void loadBannerAd() {
    _bannerAd = BannerAd(
      adUnitId: 'ca-app-pub-4870041250013322/1150669171',
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) => setState(() => _isBannerAdReady = true),
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          debugPrint('Banner ad failed to load: $error');
        },
      ),
    )..load();
  }

  void loadRewardedAd() {
    RewardedAd.load(
      adUnitId: 'ca-app-pub-4870041250013322/3163083832',
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => _rewardedAd = ad,
        onAdFailedToLoad: (error) {
          debugPrint('Rewarded ad failed to load: $error');
          _rewardedAd = null;
        },
      ),
    );
  }

  void _showRewardedAdAndCalculate() {
    if (_rewardedAd != null) {
      _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (ad) {
          ad.dispose();
          loadRewardedAd();
          _calculate(); // reklam sonrası hesaplama
        },
        onAdFailedToShowFullScreenContent: (ad, error) {
          ad.dispose();
          loadRewardedAd();
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Reklam gösterilemedi')));
        },
      );
      _rewardedAd!.show(
        onUserEarnedReward: (ad, reward) {
          // Kullanıcı ödül kazandı, burada bir işlem yapılabilir
        },
      );
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Reklam yüklenmedi')));
      _calculate(); // reklam yoksa doğrudan hesapla
    }
  }

  void _calculate() {
    double km = double.tryParse(kmController.text) ?? 0;
    double litre = double.tryParse(litreController.text) ?? 0;
    double litrePrice = double.tryParse(priceController.text) ?? 0;

    if (km == 0 || litre == 0 || litrePrice == 0) {
      setState(() => result = 'Lütfen tüm alanları eksiksiz ve doğru giriniz.');
      return;
    }

    double totalPaid = litre * litrePrice;
    double kmPerLitre = litre / km;
    kmBasinaTL = litrePrice * kmPerLitre;
    litre100Km = kmPerLitre * 100;

    double emissionFactor = 2.31;
    if (selectedFuelType == 'Dizel') emissionFactor = 2.68;
    if (selectedFuelType == 'LPG') emissionFactor = 1.51;
    karbonEmisyon = litre * emissionFactor;

    result =
        'Toplam Ödeme: ${totalPaid.toStringAsFixed(2)} TL\n'
        '1 km başı maliyet: ${kmBasinaTL.toStringAsFixed(2)} TL\n'
        '100 km\'de tüketim: ${litre100Km.toStringAsFixed(1)} L\n'
        'Litre fiyatı: ${litrePrice.toStringAsFixed(2)} TL\n'
        'Karbon emisyonu: ${karbonEmisyon.toStringAsFixed(2)} kg CO₂\n'
        'Yakıt türü: $selectedFuelType\n'
        'Model Yılı: ${selectedYear ?? "Bilinmiyor"}\n';

    setState(() {
      history.insert(0, result);
    });

    saveHistory();
  }

  @override
  Widget build(BuildContext context) {
    final logoUrl = getBrandLogoUrl(selectedBrandDisplay);
    final double maxChartY =
        [
          litreFiyat,
          kmBasinaTL,
          litre100Km,
          karbonEmisyon > 0 ? karbonEmisyon / 10 : 0.1,
        ].where((e) => e > 0).fold(1.0, (a, b) => a > b ? a : b) *
        1.2;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yakıt Maliyet Hesaplayıcı'),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: clearHistory,
            icon: const Icon(Icons.delete),
            tooltip: 'Geçmişi Temizle',
          ),
        ],
      ),
      bottomNavigationBar:
          _bannerAd != null
              ? SizedBox(
                height: _bannerAd!.size.height.toDouble(),
                child: AdWidget(ad: _bannerAd!),
              )
              : null,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (logoUrl != null)
              Image.network(logoUrl, height: 60, fit: BoxFit.contain),
            const SizedBox(height: 12),

            buildAutocomplete<String>(
              brandMap.map((e) => e['display']!).toList(),
              'Marka Seçin...',
              brandSearchController,
              (String selection) {
                final selected = brandMap.firstWhere(
                  (e) => e['display'] == selection,
                );
                setState(() {
                  selectedBrandDisplay = selected['display'];
                  selectedBrandName = selected['name'];
                  selectedModel = null;
                  selectedYear = null;
                  models.clear();
                  fetchModels(selectedBrandName!);
                });
              },
            ),
            const SizedBox(height: 12),

            buildAutocomplete<String>(
              models,
              'Model Seçin...',
              modelSearchController,
              (String selection) {
                setState(() => selectedModel = selection);
              },
            ),
            const SizedBox(height: 12),

            buildAutocomplete<String>(
              years,
              'Model Yılı Seçin...',
              TextEditingController(),
              (String year) {
                setState(() => selectedYear = year);
              },
            ),
            const SizedBox(height: 12),

            DropdownButtonFormField<String>(
              value: selectedFuelType,
              items:
                  fuelTypes
                      .map(
                        (type) =>
                            DropdownMenuItem(value: type, child: Text(type)),
                      )
                      .toList(),
              onChanged: (value) => setState(() => selectedFuelType = value!),
              decoration: InputDecoration(
                labelText: 'Yakıt Türü',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 12),

            buildTextField('Gidilen KM', kmController),
            const SizedBox(height: 12),
            buildTextField('Alınan Yakıt (Litre)', litreController),
            const SizedBox(height: 12),
            buildTextField('Güncel Litre Fiyatı (TL)', priceController),
            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: _showRewardedAdAndCalculate,
              child: const Text(
                'HESAPLA',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 20),

            if (result.isNotEmpty)
              Text(result, style: const TextStyle(fontSize: 16)),

            const SizedBox(height: 20),
            if (result.isNotEmpty)
              AspectRatio(
                aspectRatio: 2.2,
                child: BarChart(
                  BarChartData(
                    maxY: maxChartY,
                    barGroups: [
                      BarChartGroupData(
                        x: 0,
                        barRods: [
                          BarChartRodData(
                            toY: litreFiyat,
                            color: Colors.blue,
                            width: 14,
                          ),
                        ],
                      ),
                      BarChartGroupData(
                        x: 1,
                        barRods: [
                          BarChartRodData(
                            toY: kmBasinaTL,
                            color: Colors.green,
                            width: 14,
                          ),
                        ],
                      ),
                      BarChartGroupData(
                        x: 2,
                        barRods: [
                          BarChartRodData(
                            toY: litre100Km,
                            color: Colors.orange,
                            width: 14,
                          ),
                        ],
                      ),
                      BarChartGroupData(
                        x: 3,
                        barRods: [
                          BarChartRodData(
                            toY: karbonEmisyon / 10,
                            color: Colors.red,
                            width: 14,
                          ),
                        ],
                      ),
                    ],
                    titlesData: FlTitlesData(
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (value, _) {
                            switch (value.toInt()) {
                              case 0:
                                return const Text(
                                  'Litre\nTL',
                                  textAlign: TextAlign.center,
                                );
                              case 1:
                                return const Text(
                                  '1km\nTL',
                                  textAlign: TextAlign.center,
                                );
                              case 2:
                                return const Text(
                                  '100km\nL',
                                  textAlign: TextAlign.center,
                                );
                              case 3:
                                return const Text(
                                  'CO₂\n10kg',
                                  textAlign: TextAlign.center,
                                );
                              default:
                                return const Text('');
                            }
                          },
                        ),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(showTitles: true),
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                  ),
                ),
              ),

            const SizedBox(height: 30),
            if (history.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '🕘 Geçmiş Hesaplamalar:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  for (var item in history.take(5))
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color.fromARGB(255, 0, 0, 0),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(item, style: const TextStyle(fontSize: 14)),
                    ),
                ],
              ),
            const SizedBox(height: 40),
            const Divider(),
            const Center(
              child: Text(
                'Copyright:Neo Klotho',
                style: TextStyle(color: Colors.grey),
              ),
            ),
            const Center(
              child: Text(
                'Author:Ferhat K.',
                style: TextStyle(color: Colors.grey),
              ),
            ),
            const SizedBox(height: 5),

            Center(
              child: SizedBox(
                width: 50,
                height: 50,
                child: Image.asset(
                  'assets/logos/back22.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
