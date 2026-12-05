// Saran singkat per kelas kematangan buah.

const Map<String, String> kAdvicePerClass = {
  'banana_unripe':
      'Pisang masih hijau. Simpan di suhu ruang 2–3 hari sampai matang.',
  'banana_ripe':
      'Pisang sudah matang sempurna. Bagus dimakan sekarang!',
  'banana_overripe':
      'Pisang sudah terlalu matang. Cocok untuk buat smoothie atau banana bread.',
  'tomato_unripe':
      'Tomat masih mentah. Simpan di suhu ruang, hindari kulkas, tunggu 3–5 hari.',
  'tomato_ripe':
      'Tomat sudah matang. Siap digunakan untuk masak atau salad.',
  'tomato_overripe':
      'Tomat terlalu matang. Segera gunakan untuk saus atau sup.',
  'orange_unripe':
      'Jeruk tampak belum matang. Tunggu beberapa hari atau cek rasa-nya.',
  'orange_ripe':
      'Jeruk terlihat matang. Siap dimakan atau dijus!',
  'orange_overripe':
      'Jeruk sudah terlalu matang. Segera konsumsi sebelum rusak.',
  'not_fruit':
      'Objek tidak dikenali sebagai buah. Coba arahkan kamera ke pisang, tomat, atau jeruk.',
};

/// Catatan khusus untuk jeruk (pendeteksian berdasarkan kulit).
const String kOrangeDisclaimer =
    'Catatan: Hasil untuk jeruk adalah perkiraan berdasarkan tampilan kulit saja.';
