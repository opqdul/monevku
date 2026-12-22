/// Acuan upah minimum bawaan aplikasi.
///
/// Endpoint `regency-minimum-wages` di API MagangHub khusus admin, sehingga
/// peserta tidak bisa mengambilnya sendiri. Tabel ini disusun dari besaran resmi
/// tahun 2026 (SK Gubernur, dirangkum beberapa sumber) supaya hitungan uang saku
/// tetap berjalan untuk wilayah mana pun, lalu pengguna bisa menimpanya manual.
///
/// Nilai ini perkiraan bawaan, bukan pengganti dokumen resmi.
library;

/// Tahun berlaku untuk seluruh angka di berkas ini.
const umkDataYear = 2026;

/// UMK kabupaten/kota, dipakai lebih dulu karena selalu lebih tinggi dari UMP.
const regencyMinimumWages = <String, UmkArea>{
  '3271': UmkArea('Kota Bogor', 5437203),
  '3275': UmkArea('Kota Bekasi', 5999443),
  '3216': UmkArea('Kabupaten Bekasi', 5938885),
  '3215': UmkArea('Kabupaten Karawang', 5886853),
  '3276': UmkArea('Kota Depok', 5522662),
  '3672': UmkArea('Kota Cilegon', 5469923),
  '3671': UmkArea('Kota Tangerang', 5399406),
  '2171': UmkArea('Kota Batam', 5357982),
  '3578': UmkArea('Kota Surabaya', 5288796),
  '3674': UmkArea('Kota Tangerang Selatan', 5247870),
};

/// UMP provinsi, dipakai sebagai cadangan saat kota/kabupatennya tidak punya
/// acuan khusus. Dikunci memakai dua digit awal kode wilayah.
const provinceMinimumWages = <String, UmkArea>{
  '11': UmkArea('Provinsi Aceh', 3932552),
  '12': UmkArea('Provinsi Sumatera Utara', 3228971),
  '13': UmkArea('Provinsi Sumatera Barat', 3182955),
  '14': UmkArea('Provinsi Riau', 3780496),
  '15': UmkArea('Provinsi Jambi', 3471497),
  '16': UmkArea('Provinsi Sumatera Selatan', 3942963),
  '17': UmkArea('Provinsi Bengkulu', 2827250),
  '18': UmkArea('Provinsi Lampung', 3047734),
  '19': UmkArea('Provinsi Kepulauan Bangka Belitung', 4035000),
  '21': UmkArea('Provinsi Kepulauan Riau', 3879520),
  '31': UmkArea('Provinsi DKI Jakarta', 5729876),
  '32': UmkArea('Provinsi Jawa Barat', 2317601),
  '33': UmkArea('Provinsi Jawa Tengah', 2327386),
  '34': UmkArea('Provinsi DI Yogyakarta', 2417495),
  '35': UmkArea('Provinsi Jawa Timur', 2446881),
  '36': UmkArea('Provinsi Banten', 3100881),
  '51': UmkArea('Provinsi Bali', 3207459),
  '52': UmkArea('Provinsi Nusa Tenggara Barat', 2673861),
  '53': UmkArea('Provinsi Nusa Tenggara Timur', 2455898),
  '61': UmkArea('Provinsi Kalimantan Barat', 3054552),
  '62': UmkArea('Provinsi Kalimantan Tengah', 3686138),
  '63': UmkArea('Provinsi Kalimantan Selatan', 3725000),
  '64': UmkArea('Provinsi Kalimantan Timur', 3762431),
  '65': UmkArea('Provinsi Kalimantan Utara', 3775243),
  '71': UmkArea('Provinsi Sulawesi Utara', 4002630),
  '72': UmkArea('Provinsi Sulawesi Tengah', 3179565),
  '73': UmkArea('Provinsi Sulawesi Selatan', 3921088),
  '74': UmkArea('Provinsi Sulawesi Tenggara', 3306496),
  '75': UmkArea('Provinsi Gorontalo', 3405144),
  '76': UmkArea('Provinsi Sulawesi Barat', 3315934),
  '81': UmkArea('Provinsi Maluku', 3334490),
  '82': UmkArea('Provinsi Maluku Utara', 3552840),
  '91': UmkArea('Provinsi Papua', 4436283),
  '92': UmkArea('Provinsi Papua Barat', 3841000),
  '93': UmkArea('Provinsi Papua Selatan', 4508100),
  '94': UmkArea('Provinsi Papua Tengah', 4285848),
  '95': UmkArea('Provinsi Papua Pegunungan', 4508714),
  '96': UmkArea('Provinsi Papua Barat Daya', 3766000),
};

/// Kata kunci nama wilayah, dipakai kalau kode wilayah tidak tersedia dari API.
/// Urutan penting: frasa yang lebih spesifik (mis. "tangerang selatan",
/// "kabupaten bekasi", "kabupaten bogor") wajib mendahului kata pendeknya.
const areaNameKeywords = <String, String>{
  'tangerang selatan': '3674',
  'kabupaten tangerang': '36',
  'kab. tangerang': '36',
  'kota tangerang': '3671',
  'tangerang': '3671',
  'kabupaten bekasi': '3216',
  'kab. bekasi': '3216',
  'kota bekasi': '3275',
  'bekasi': '3275',
  'kabupaten bogor': '32',
  'kab. bogor': '32',
  'kota bogor': '3271',
  'bogor': '3271',
  'jakarta': '31',
  'depok': '3276',
  'karawang': '3215',
  'cilegon': '3672',
  'batam': '2171',
  'surabaya': '3578',
  'bandung': '32',
  'semarang': '33',
  'yogyakarta': '34',
  'malang': '35',
  'medan': '12',
  'palembang': '16',
  'makassar': '73',
  'denpasar': '51',
  'balikpapan': '64',
  'samarinda': '64',
  'pontianak': '61',
  'manado': '71',
  'padang': '13',
  'pekanbaru': '14',
};

/// Satu acuan upah minimum: nama wilayah dan besaran per bulan.
class UmkArea {
  const UmkArea(this.name, this.amount);

  final String name;
  final int amount;

  bool get isRegency => name.startsWith('Kota') || name.startsWith('Kabupaten');
}
