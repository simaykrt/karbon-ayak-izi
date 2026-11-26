/// Emisyon kaynakları ve varsayılan emisyon faktörleri (kg CO2e / birim).
///
/// Değerler GHG Protocol yaklaşımı, IPCC AR5 küresel ısınma potansiyelleri ve
/// DEFRA/DESNZ dönüşüm faktörleri esas alınarak yaklaşık olarak belirlenmiştir.
library;

class Kaynak {
  const Kaynak(this.anahtar, this.ad, this.birim, this.kapsam, this.grup, this.faktor);

  final String anahtar;
  final String ad;
  final String birim;

  /// 1: doğrudan, 2: satın alınan enerji, 3: diğer dolaylı
  final int kapsam;
  final String grup;
  final double faktor;
}

const kapsamAciklamalari = {
  1: 'Kapsam 1 · Doğrudan emisyonlar',
  2: 'Kapsam 2 · Satın alınan enerji',
  3: 'Kapsam 3 · Diğer dolaylı emisyonlar',
};

const kaynaklar = [
  Kaynak('natural_gas', 'Doğal gaz', 'm³', 1, 'Sabit yanma', 2.02),
  Kaynak('coal', 'Kömür', 'ton', 1, 'Sabit yanma', 2403),
  Kaynak('fuel_oil', 'Fuel-oil', 'L', 1, 'Sabit yanma', 3.17),
  Kaynak('lpg', 'LPG', 'kg', 1, 'Sabit yanma', 2.94),
  Kaynak('diesel_stationary', 'Motorin (jeneratör / kazan)', 'L', 1, 'Sabit yanma', 2.68),
  Kaynak('diesel_fleet', 'Motorin (şirket araçları)', 'L', 1, 'Şirket araçları', 2.68),
  Kaynak('gasoline_fleet', 'Benzin (şirket araçları)', 'L', 1, 'Şirket araçları', 2.31),
  Kaynak('ref_r410a', 'Soğutucu gaz R-410A', 'kg', 1, 'Soğutucu gaz dolumu', 2088),
  Kaynak('ref_r134a', 'Soğutucu gaz R-134a', 'kg', 1, 'Soğutucu gaz dolumu', 1430),
  Kaynak('ref_r404a', 'Soğutucu gaz R-404A', 'kg', 1, 'Soğutucu gaz dolumu', 3922),
  Kaynak('ref_r32', 'Soğutucu gaz R-32', 'kg', 1, 'Soğutucu gaz dolumu', 675),
  Kaynak('electricity', 'Şebeke elektriği', 'kWh', 2, 'Satın alınan enerji', 0.442),
  Kaynak('electricity_renewable', 'Yenilenebilir elektrik', 'kWh', 2, 'Satın alınan enerji', 0),
  Kaynak('district_heat', 'Satın alınan ısı / buhar', 'kWh', 2, 'Satın alınan enerji', 0.17),
  Kaynak('water', 'Şebeke suyu', 'm³', 3, 'Su ve atık', 0.38),
  Kaynak('waste_landfill', 'Atık (düzenli depolama)', 'kg', 3, 'Su ve atık', 0.467),
  Kaynak('waste_recycled', 'Atık (geri dönüşüm)', 'kg', 3, 'Su ve atık', 0.021),
  Kaynak('paper', 'Kâğıt', 'kg', 3, 'Su ve atık', 0.919),
  Kaynak('flight_domestic', 'Yurt içi uçuş', 'yolcu·km', 3, 'Seyahat', 0.246),
  Kaynak('flight_international', 'Yurt dışı uçuş', 'yolcu·km', 3, 'Seyahat', 0.19),
  Kaynak('business_car', 'İş seyahati (araç)', 'km', 3, 'Seyahat', 0.17),
  Kaynak('commute', 'Çalışan ulaşımı', 'yolcu·km', 3, 'Seyahat', 0.1),
  Kaynak('freight_road', 'Nakliye (karayolu)', 'ton·km', 3, 'Lojistik', 0.107),
  Kaynak('freight_sea', 'Nakliye (deniz yolu)', 'ton·km', 3, 'Lojistik', 0.016),
];

final kaynakHaritasi = {for (final k in kaynaklar) k.anahtar: k};

const tesisTurleri = [
  'Fabrika',
  'Şirket / Ofis',
  'Depo / Lojistik',
  'Mağaza',
  'Hastane',
  'Otel',
  'Okul / Kampüs',
  'Diğer'
];
