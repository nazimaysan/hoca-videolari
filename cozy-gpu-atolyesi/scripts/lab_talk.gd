class_name LabTalk
extends RefCounted
## Yapay zekânın soruları ve lafları. Her soru: [soru, doğru cevap, komik cevap].

const BANK := {
	"resim": [
		["Gökyüzü ne renk?", "Mavi", "Perşembe"],
		["Kedinin kaç kulağı var?", "İki", "On dört, hepsi sol"],
		["Limon ne renk?", "Sarı", "Ekşi"],
		["Çimen ne renk?", "Yeşil", "Gıdıklayan"],
		["Kırmızıyla sarı ne yapar?", "Turuncu", "Kavga"],
		["Kar ne renk?", "Beyaz", "Soğuk"],
		["Güneş nasıl çizilir?", "Yuvarlak", "Dört tekerlekli"],
		["Balık nerede çizilir?", "Suda", "Otobüste"],
		["Maviyle sarı ne yapar?", "Yeşil", "Makarna"],
		["Evin üstünde ne olur?", "Çatı", "Şapka"],
		["Fil büyük mü çizilir?", "Evet", "Cebe sığacak kadar"],
		["Ağacın tepesinde ne var?", "Yapraklar", "İnternet"],
		["Gölge nereye düşer?", "Yere", "Sırtüstü"],
		["Kelebeğin nesi renkli?", "Kanatları", "Faturası"],
		["Gece ne renktir?", "Koyu mavi", "Uykulu"],
		["Penguen kaç renk?", "Siyah, beyaz", "Papyon rengi"],
	],
	"muzik": [
		["Davul nasıl çalınır?", "Vurarak", "Zile basarak"],
		["Ninni ne zaman söylenir?", "Uyurken", "Trafikte"],
		["Piyanonun nesi var?", "Tuşları", "Dört bacağı ve kuyruğu"],
		["Gitarın nesi titrer?", "Telleri", "Dizleri"],
		["Flüte ne yapılır?", "Üflenir", "Tuz atılır"],
		["Kaç nota var?", "Yedi", "Bir kilo"],
		["Şarkıyı kim söyler?", "Şarkıcı", "Buzdolabı"],
		["Do'dan sonra ne gelir?", "Re", "Lma"],
		["Kemanın yanında ne var?", "Yayı", "Turşusu"],
		["Müzik neyle duyulur?", "Kulakla", "Dirsekle"],
		["Fısıltı nasıl bir ses?", "Alçak", "Uzun boylu"],
		["Koro kaç kişidir?", "Kalabalık", "Yarım"],
		["Kuş ne yapar?", "Öter", "Havlar, sonra özür diler"],
		["Alkış neyle olur?", "Ellerle", "Lahanayla"],
		["Hızlı şarkıda ne yapılır?", "Dans edilir", "Kuyruğa girilir"],
		["Plak ne yapar?", "Döner", "Düşünür"],
	],
	"sohbet": [
		["Birine rastlayınca ne denir?", "Merhaba", "Fatura"],
		["Çay nasıl içilir?", "Sıcak", "Çatalla"],
		["Kedi ne der?", "Miyav", "Sayın yolcularımız"],
		["Yağmurda ne açılır?", "Şemsiye", "Karpuz"],
		["Gece ne yapılır?", "Uyunur", "Güneşlenilir"],
		["Hediye alınca ne denir?", "Teşekkürler", "Neden kare?"],
		["Bir haftada kaç gün var?", "Yedi", "Bazen"],
		["Üşüyen ne giyer?", "Hırka", "Kapı"],
		["Köpek ne sever?", "Kemik", "Vergi"],
		["Kahvaltı ne zaman?", "Sabah", "2009'da"],
		["Ağaçta ne yetişir?", "Elma", "Çorap"],
		["Balık uçar mı?", "Hayır", "Bileti varsa"],
		["Doğum gününde ne kesilir?", "Pasta", "İnternet"],
		["Su kaynayınca ne çıkar?", "Buhar", "Komşu"],
		["Kitap ne yapılır?", "Okunur", "Sulanır"],
		["Yolda önce ne yapılır?", "Sağa sola bakılır", "Şiir okunur"],
	],
	"oyun": [
		["Topa neyle vurulur?", "Ayakla", "Kaşla"],
		["Yarışı kim kazanır?", "İlk gelen", "En çok el sallayan"],
		["Satrançta ne korunur?", "Şah", "Buzdolabı"],
		["Saklambaçta ne yapılır?", "Saklanılır", "Fatura ödenir"],
		["Zıplamak için ne lazım?", "Boşluk tuşu", "Dilekçe"],
		["Canın bitince ne olur?", "Baştan başlarsın", "Çorba gelir"],
		["Lavdan ne yapılır?", "Kaçılır", "Kahve"],
		["Anahtar neyi açar?", "Kapıyı", "Konuyu"],
		["Zarda en büyük sayı?", "Altı", "Yeşil"],
		["Hazine nerede saklanır?", "Sandıkta", "Yoğurtta"],
		["Takım oyununda ne yapılır?", "Yardımlaşılır", "Küsülür"],
		["Yılan oyununda ne yenir?", "Elma", "Kural kitabı"],
		["Kalede kim durur?", "Kaleci", "Postacı"],
		["Harita ne işe yarar?", "Yol bulmaya", "Sarma sarmaya"],
		["Seviye atlayınca ne olur?", "Güçlenirsin", "Emekli olursun"],
		["Oyun bitince ne denir?", "İyi oyundu", "Bu benim ayakkabım"],
	],
}
const LINES := {
	"resim": ["Bugün bir bulut çizdim, kediye benzedi.", "Turuncu en sevdiğim renk.", "Seni de çizeyim mi?", "Mor, mavinin ceketli hâli."],
	"muzik": ["Fanın sesi si bemol.", "Bir şarkı yazdım, adı Kablo.", "Ritim tut, ben söylerim.", "Yağmur da bir davulcu."],
	"sohbet": ["Merhaba, bugün nasılsın?", "Çayını içtin mi?", "Seninle konuşmak güzel.", "Bir şey sor, bilirsem söylerim."],
	"oyun": ["Bir oyun daha oynayalım mı?", "Seni satrançta yenebilirim. Belki.", "Zıpladım, düşmedim.", "Hazineyi buldum, içi vida dolu."],
}
const NOISE := ["bip", "zrt", "mırp", "blup", "tık", "bop", "vızz"]
const NAMES: Array[String] = ["Bıdık", "Cevher", "Zıpzıp", "Mercimek", "Pırıl", "Düğme", "Tosun", "Bilge", "Kıvılcım", "Pıtır", "Fındık", "Uzay", "Nokta", "Çıtır", "Maviş", "Kahkaha"]


## Az eğitilmişken kelimeler karışır.
static func garble(text: String, smarts: float, rng: RandomNumberGenerator) -> String:
	var words := text.split(" ")
	for i in words.size():
		if rng.randf() * 100.0 > smarts + 8.0:
			words[i] = NOISE[rng.randi_range(0, NOISE.size() - 1)]
	var said := " ".join(words)
	return said.left(1).to_upper() + said.substr(1)


static func line(topic: String, smarts: float, rng: RandomNumberGenerator) -> String:
	var list: Array = LINES[topic]
	return garble(list[rng.randi_range(0, list.size() - 1)], smarts, rng)
