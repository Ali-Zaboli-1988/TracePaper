import 'fonts_available.dart';

/// فونت پیش‌فرض اپ.
const String kDefaultFontFamily = 'NotoNastaliq';

/// دسته‌بندی سبک خط.
const String kCatNastaliq = 'نستعلیق';
const String kCatNaskh = 'نسخ';
const String kCatRuqaa = 'ثلث و رقعه';
const String kCatKufi = 'کوفی';
const String kCatTitr = 'تیتر و تزئینی';
const String kCatModern = 'مدرن';
const String kCatLatin = 'لاتین';
const String kCatCustom = 'سفارشی';

/// ترتیب نمایش دسته‌ها در فهرست انتخاب فونت.
const List<String> kCategoryOrder = <String>[
  kCatNastaliq,
  kCatRuqaa,
  kCatNaskh,
  kCatKufi,
  kCatTitr,
  kCatModern,
  kCatLatin,
  kCatCustom,
];

/// یک فونت در فهرست انتخاب کاربر.
class AppFont {
  const AppFont({
    required this.family,
    required this.label,
    required this.category,
    required this.baseHeight,
  });

  /// نام خانواده فونت، همان چیزی که در pubspec.yaml ثبت شده است.
  final String family;

  /// نام فارسی برای نمایش به کاربر.
  final String label;

  /// دسته‌بندی سبک خط.
  final String category;

  /// فاصله خط پیشنهادی برای این سبک.
  final double baseHeight;
}

/// فهرست کامل فونت‌هایی که اپ می‌شناسد.
/// فقط آنهایی نمایش داده می‌شوند که فایلشان واقعاً نصب شده باشد.
const List<AppFont> _kKnownFonts = <AppFont>[
  // --- نستعلیق ---
  AppFont(
    family: 'NotoNastaliq',
    label: 'نستعلیق نوتو',
    category: kCatNastaliq,
    baseHeight: 2.4,
  ),
  AppFont(
    family: 'Gulzar',
    label: 'گلزار نستعلیق',
    category: kCatNastaliq,
    baseHeight: 2.6,
  ),
  AppFont(
    family: 'Mirza',
    label: 'میرزا',
    category: kCatNastaliq,
    baseHeight: 2.0,
  ),

  // --- ثلث و رقعه ---
  AppFont(
    family: 'ArefRuqaa',
    label: 'عارف رقعه',
    category: kCatRuqaa,
    baseHeight: 2.0,
  ),

  // --- نسخ ---
  AppFont(
    family: 'Amiri',
    label: 'امیری',
    category: kCatNaskh,
    baseHeight: 1.9,
  ),
  AppFont(
    family: 'ScheherazadeNew',
    label: 'شهرزاد',
    category: kCatNaskh,
    baseHeight: 2.0,
  ),
  AppFont(
    family: 'Lateef',
    label: 'لطیف',
    category: kCatNaskh,
    baseHeight: 1.9,
  ),
  AppFont(
    family: 'Harmattan',
    label: 'هرمتان',
    category: kCatNaskh,
    baseHeight: 1.9,
  ),
  AppFont(
    family: 'Alkalami',
    label: 'القلمی',
    category: kCatNaskh,
    baseHeight: 2.1,
  ),
  AppFont(
    family: 'NotoNaskhArabic',
    label: 'نسخ نوتو',
    category: kCatNaskh,
    baseHeight: 1.9,
  ),
  AppFont(
    family: 'MarkaziText',
    label: 'مرکزی',
    category: kCatNaskh,
    baseHeight: 1.8,
  ),

  // --- کوفی ---
  AppFont(
    family: 'ReemKufi',
    label: 'ریم کوفی',
    category: kCatKufi,
    baseHeight: 1.7,
  ),
  AppFont(
    family: 'NotoKufiArabic',
    label: 'کوفی نوتو',
    category: kCatKufi,
    baseHeight: 1.7,
  ),
  AppFont(
    family: 'Qahiri',
    label: 'قاهری',
    category: kCatKufi,
    baseHeight: 1.8,
  ),

  // --- تیتر و تزئینی ---
  AppFont(
    family: 'Lalezar',
    label: 'لاله‌زار',
    category: kCatTitr,
    baseHeight: 1.8,
  ),
  AppFont(
    family: 'Katibeh',
    label: 'کتیبه',
    category: kCatTitr,
    baseHeight: 2.0,
  ),
  AppFont(
    family: 'Rakkas',
    label: 'رقاص',
    category: kCatTitr,
    baseHeight: 1.8,
  ),
  AppFont(
    family: 'Jomhuria',
    label: 'جمهوریه',
    category: kCatTitr,
    baseHeight: 1.8,
  ),

  // --- مدرن ---
  AppFont(
    family: 'Vazirmatn',
    label: 'وزیر',
    category: kCatModern,
    baseHeight: 1.7,
  ),
  AppFont(
    family: 'ElMessiri',
    label: 'المسیری',
    category: kCatModern,
    baseHeight: 1.7,
  ),
  AppFont(
    family: 'Changa',
    label: 'چنگا',
    category: kCatModern,
    baseHeight: 1.7,
  ),
  AppFont(
    family: 'Cairo',
    label: 'قاهره',
    category: kCatModern,
    baseHeight: 1.7,
  ),
  AppFont(
    family: 'Tajawal',
    label: 'تجوال',
    category: kCatModern,
    baseHeight: 1.7,
  ),
  AppFont(
    family: 'Almarai',
    label: 'المرعی',
    category: kCatModern,
    baseHeight: 1.7,
  ),
  AppFont(
    family: 'Mada',
    label: 'مدی',
    category: kCatModern,
    baseHeight: 1.7,
  ),

  // --- لاتین ---
  AppFont(
    family: 'Roboto',
    label: 'Roboto',
    category: kCatLatin,
    baseHeight: 1.4,
  ),
  AppFont(
    family: 'Montserrat',
    label: 'Montserrat',
    category: kCatLatin,
    baseHeight: 1.4,
  ),
  AppFont(
    family: 'PlayfairDisplay',
    label: 'Playfair Display',
    category: kCatLatin,
    baseHeight: 1.4,
  ),
  AppFont(
    family: 'Oswald',
    label: 'Oswald',
    category: kCatLatin,
    baseHeight: 1.4,
  ),
  AppFont(
    family: 'BebasNeue',
    label: 'Bebas Neue',
    category: kCatLatin,
    baseHeight: 1.3,
  ),
  AppFont(
    family: 'Lobster',
    label: 'Lobster',
    category: kCatLatin,
    baseHeight: 1.5,
  ),
  AppFont(
    family: 'Pacifico',
    label: 'Pacifico',
    category: kCatLatin,
    baseHeight: 1.7,
  ),
  AppFont(
    family: 'DancingScript',
    label: 'Dancing Script',
    category: kCatLatin,
    baseHeight: 1.6,
  ),
  AppFont(
    family: 'GreatVibes',
    label: 'Great Vibes',
    category: kCatLatin,
    baseHeight: 1.7,
  ),
  AppFont(
    family: 'Caveat',
    label: 'Caveat',
    category: kCatLatin,
    baseHeight: 1.5,
  ),
];

/// فهرست فونت‌های قابل استفاده: شناخته‌شده‌های نصب‌شده به‌علاوه فونت‌های سفارشی.
List<AppFont> buildFontList() {
  final List<AppFont> result = <AppFont>[];

  for (final AppFont font in _kKnownFonts) {
    if (kAvailableFamilies.contains(font.family)) {
      result.add(font);
    }
  }

  for (final List<String> custom in kCustomFonts) {
    result.add(
      AppFont(
        family: custom[0],
        label: custom[1],
        category: kCatCustom,
        baseHeight: 2.0,
      ),
    );
  }

  return result;
}

/// اگر فونت ذخیره‌شده دیگر نصب نباشد، به اولین فونت موجود برمی‌گردد.
String resolveFamily(String family, List<AppFont> fonts) {
  for (final AppFont font in fonts) {
    if (font.family == family) return family;
  }
  if (fonts.isNotEmpty) return fonts.first.family;
  return kDefaultFontFamily;
}

/// فاصله خط پیشنهادی یک فونت.
double baseHeightOf(String family, List<AppFont> fonts) {
  for (final AppFont font in fonts) {
    if (font.family == family) return font.baseHeight;
  }
  return 2.0;
}

/// نام فارسی یک فونت برای نمایش.
String labelOf(String family, List<AppFont> fonts) {
  for (final AppFont font in fonts) {
    if (font.family == family) return font.label;
  }
  return family;
}