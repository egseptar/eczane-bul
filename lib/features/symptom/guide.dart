/// Yalnızca yerel arama için. Kullanıcının seçimi bir tanı veya triyaj sonucu değildir.
class GuideEntry {
  final String title;
  final String? branch;
  const GuideEntry(this.title, this.branch);
  const GuideEntry.emergency(this.title) : branch = null;
  bool get urgent => branch == null;
}

const guide = [
  GuideEntry.emergency('Göğüs ağrısı veya ciddi nefes darlığı'),
  GuideEntry.emergency('Bilinç kaybı veya devam eden nöbet'),
  GuideEntry.emergency('Ani konuşma bozukluğu veya tek taraflı güçsüzlük'),
  GuideEntry.emergency('Ani görme kaybı'),
  GuideEntry.emergency('Durmayan kanama veya ağır yaralanma'),
  GuideEntry.emergency('Zehirlenme şüphesi veya ciddi yanık'),
  GuideEntry.emergency('Dil ya da boğazda ani şişme'),
  GuideEntry.emergency('Düşme sonrası ciddi yaralanma veya kırık şüphesi'),
  GuideEntry.emergency('Çocukta havale veya nefes almada güçlük'),
  GuideEntry('Ağız ve diş ağrısı', 'Ağız ve Diş Sağlığı'),
  GuideEntry('Alerjik nezle', 'Aile Hekimliği'),
  GuideEntry('Baş ağrısı (tekrarlayan)', 'Aile Hekimliği'),
  GuideEntry('Bel ve boyun ağrısı', 'Fiziksel Tıp ve Rehabilitasyon'),
  GuideEntry('Burun tıkanıklığı ve sinüs sorunları', 'Kulak Burun Boğaz'),
  GuideEntry('Ciltte kaşıntı ve döküntü', 'Deri ve Zührevi Hastalıkları'),
  GuideEntry('Çocuk sağlığı ve gelişimi', 'Çocuk Sağlığı ve Hastalıkları'),
  GuideEntry('Diz ve eklem ağrısı', 'Ortopedi ve Travmatoloji'),
  GuideEntry('Gebelik takibi', 'Kadın Hastalıkları ve Doğum'),
  GuideEntry('Göz kuruluğu ve gözlük kontrolü', 'Göz Hastalıkları'),
  GuideEntry('Halsizlik ve yorgunluk', 'Aile Hekimliği'),
  GuideEntry('İdrar yaparken yanma', 'Aile Hekimliği'),
  GuideEntry('Kaygı ve stres', 'Ruh Sağlığı ve Hastalıkları'),
  GuideEntry('Kulak ağrısı ve işitme sorunları', 'Kulak Burun Boğaz'),
  GuideEntry('Mide yanması ve hazımsızlık', 'Aile Hekimliği'),
  GuideEntry('Öksürük (uzun süren)', 'Göğüs Hastalıkları'),
  GuideEntry('Regl düzensizliği', 'Kadın Hastalıkları ve Doğum'),
  GuideEntry('Saç dökülmesi', 'Deri ve Zührevi Hastalıkları'),
  GuideEntry('Şeker ve tansiyon takibi', 'Aile Hekimliği'),
  GuideEntry('Uyku sorunları', 'Aile Hekimliği'),
  GuideEntry('Diğer / hangi bölümü seçeceğimi bilmiyorum', 'Aile Hekimliği'),
];
