import '../data/measurement.dart';

import 'package:material_ui/material_ui.dart';

import '../data/customer_store.dart';
import '../data/jalali.dart';
import 'appearance.dart';

enum AppLanguage {
  fa('فارسی', TextDirection.rtl),
  en('English', TextDirection.ltr);

  const AppLanguage(this.nativeName, this.direction);
  final String nativeName;
  final TextDirection direction;
}

/// Makes the current [Tr] available to every widget, dialog and route.
class TrScope extends InheritedWidget {
  const TrScope({super.key, required this.tr, required super.child});
  final Tr tr;

  @override
  bool updateShouldNotify(TrScope old) =>
      old.tr.language != tr.language || old.tr.unit != tr.unit;
}

/// All user-facing text, in Persian (Dari) and English.
class Tr {
  const Tr(this.language, [this.unit = LengthUnit.cm]);
  final LengthUnit unit;
  String get sandStitch => isFa ? 'سند دوزی' : 'Sand stitching';
  String styleName(String name, String dari) => isFa
      ? dari
      : const {
              'pakistani': 'Pakistani',
              'indian': 'Indian',
              'arabic': 'Arabic',
              'reverse': 'Reverse collar',
              'cuffed': 'Cuffed',
              'plain': 'Plain',
              'round': 'Round',
              'square': 'Square',
              'pleated': 'Pleated',
              'side': 'Side pocket',
              'front': 'Front pocket',
            }[name] ??
            name;
  String measurement(Measurement field) => isFa ? field.label : field.english;
  String length(double cm) => n(unit.format(cm));
  final AppLanguage language;

  static Tr of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TrScope>()?.tr ??
      const Tr(AppLanguage.fa);

  bool get isFa => language == AppLanguage.fa;
  String _t(String en, String fa) => isFa ? fa : en;

  /// Persian digits in Persian mode.
  String n(Object value) {
    final text = '$value';
    if (!isFa) return text;
    const digits = '۰۱۲۳۴۵۶۷۸۹';
    return text.replaceAllMapped(
      RegExp('[0-9]'),
      (m) => digits[int.parse(m[0]!)],
    );
  }

  /// A stored `yyyy-mm-dd` date: shamsi (e.g. ۱۴۰۵/۰۹/۰۲) in Persian,
  /// unchanged in English.
  String date(String? iso) {
    if (iso == null) return notSet;
    final day = DateTime.tryParse(iso);
    if (day == null) return iso;
    return isFa ? n(formatJalali(day)) : iso;
  }

  /// Date and time, e.g. for "last backup".
  String dateTime(DateTime when) {
    String two(int value) => value.toString().padLeft(2, '0');
    final time = '${two(when.hour)}:${two(when.minute)}';
    final day = isFa
        ? formatJalali(when)
        : '${when.year}-${two(when.month)}-${two(when.day)}';
    return n('$day  $time');
  }

  // Date picker
  String get today => _t('Today', 'امروز');
  String get ok => _t('OK', 'تأیید');
  String get previousMonth => _t('Previous month', 'ماه قبل');
  String get nextMonth => _t('Next month', 'ماه بعد');
  List<String> get weekdays => const ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];

  // Customer profile
  String get gender => _t('Gender', 'جنسیت');
  String genderName(Gender value) => switch (value) {
    Gender.male => _t('Male', 'مرد'),
    Gender.female => _t('Female', 'زن'),
  };
  String get customerPhoto => _t('Customer photo', 'عکس مشتری');
  String get addPhoto => _t('Add photo', 'افزودن عکس');
  String get changePhoto => _t('Change photo', 'تغییر عکس');
  String get removePhoto => _t('Remove photo', 'حذف عکس');
  String get photoFailed => _t(
    'Could not use this photo. Choose a JPEG or PNG up to 8 MB.',
    'این عکس قابل استفاده نیست. JPEG یا PNG تا ۸ مگابایت انتخاب کنید.',
  );

  // Brand
  String get appName => 'Quraishi Tailor';
  String get appTagline =>
      _t('Professional tailoring app', 'اپلیکیشن حرفه‌ای خیاطی');
  String get studio => _t('TAILORING STUDIO', 'خیاطی حرفه‌ای');

  // Common
  String get back => _t('Back', 'بازگشت');
  String get cancel => _t('Cancel', 'لغو');
  String get save => _t('Save', 'ذخیره');
  String get done => _t('Done', 'تمام');
  String get close => _t('Close', 'بستن');
  String get retry => _t('Retry', 'تلاش دوباره');
  String get previous => _t('Previous', 'قبلی');
  String get next => _t('Next', 'بعدی');
  String get more => _t('More', 'بیشتر');
  String get edit => _t('Edit', 'ویرایش');
  String get share => _t('Share', 'اشتراک');
  String get delete => _t('Delete', 'حذف');
  String get view => _t('View', 'نمایش');
  String get optional => _t('Optional', 'اختیاری');
  String get notSet => _t('Not set', 'تعیین نشده');
  String get storageUnavailable =>
      _t('Storage unavailable', 'حافظهٔ برنامه در دسترس نیست');
  String get storageUnavailableBody => _t(
    'Local storage could not be opened on this device.',
    'حافظهٔ محلی این دستگاه باز نشد.',
  );
  String get afn => _t('AFN', 'افغانی');

  // Gallery
  String get galleryTitle => _t('Design Gallery', 'گالری نمونه کارها');
  String get galleryDescription => _t(
    'Your finest work, beautifully displayed',
    'طرح‌ها و دوخت‌های حرفه‌ای شما',
  );
  String get galleryKicker => _t('Showcase your craft', 'نمونه کارهای شما');
  String get addDesign => _t('Add design', 'افزودن طرح');
  String get searchDesigns => _t('Search the gallery…', 'جستجو در گالری…');
  String get all => _t('All', 'همه');
  String get favorites => _t('Favorites', 'علاقه‌مندی');
  String category(DesignCategory value) => switch (value) {
    DesignCategory.local => _t('Local', 'محلی'),
    DesignCategory.women => _t('Women', 'زنانه'),
    DesignCategory.men => _t('Men', 'مردانه'),
    DesignCategory.formal => _t('Formal', 'مجلسی'),
    DesignCategory.other => _t('Other', 'سایر'),
  };
  String get newestFirst => _t('Newest first', 'جدیدترین');
  String get byName => _t('Sort by name', 'بر اساس نام');
  String get emptyGalleryTitle =>
      _t('Your gallery is waiting', 'گالری شما منتظر اولین طرح است');
  String get emptyGalleryBody => _t(
    'Add photos of your finest suits, dresses and embroidery to show every customer.',
    'عکس بهترین کرتی، پیراهن و گلدوزی‌های خود را اضافه کنید تا به هر مشتری نشان دهید.',
  );
  String get noDesignsTitle => _t('No matching designs', 'طرحی پیدا نشد');
  String get noDesignsBody =>
      _t('Try another name or category.', 'نام یا دستهٔ دیگری را امتحان کنید.');
  String get addPhotoTitle => _t('Add a new photo', 'افزودن عکس جدید');
  String get takePhoto => _t('Take photo with camera', 'گرفتن عکس با دوربین');
  String get takePhotoHint =>
      _t('Confirm before it is saved', 'پیش از ذخیره تأیید می‌کنید');
  String get choosePhoto =>
      _t('Choose from gallery / files', 'انتخاب از گالری / فایل‌ها');
  String get choosePhotoHint =>
      _t('JPEG or PNG, up to 8 MB', 'JPEG یا PNG، حداکثر ۸ مگابایت');
  String get categoryLabel => _t('Category', 'دسته‌بندی');
  String get savePhotoTitle =>
      _t('Save this design photo?', 'این عکس ذخیره شود؟');
  String get savePhoto => _t('Save photo', 'ذخیره عکس');
  String get designSaved =>
      _t('Design saved on this device.', 'طرح در این دستگاه ذخیره شد.');
  String get cameraUnavailable => _t(
    'Camera unavailable. Check camera access or choose a file instead.',
    'دوربین در دسترس نیست. اجازهٔ دوربین را بررسی کنید یا فایل انتخاب کنید.',
  );
  String get fileOpenFailed =>
      _t('Could not open the selected file.', 'فایل انتخاب‌شده باز نشد.');
  String get importFailed => _t(
    'Import failed. Choose a JPEG or PNG up to 8 MB and 32 megapixels.',
    'وارد کردن ناموفق بود. JPEG یا PNG تا ۸ مگابایت و ۳۲ مگاپیکسل انتخاب کنید.',
  );
  String get rename => _t('Rename', 'تغییر نام');
  String get changeCategory => _t('Change category', 'تغییر دسته‌بندی');
  String get shareImage => _t('Share image', 'اشتراک‌گذاری عکس');
  String get deleteDesignTitle => _t('Delete design?', 'طرح حذف شود؟');
  String deleteDesignBody(String name) => _t(
    'Remove “$name” from this device? This cannot be undone.',
    '«$name» از این دستگاه حذف شود؟ این کار برگشت‌پذیر نیست.',
  );
  String get renameDesign => _t('Rename design', 'تغییر نام طرح');
  String get designName => _t('Design name', 'نام طرح');
  String get designDeleted => _t('Design deleted.', 'طرح حذف شد.');
  String get designUpdated => _t('Design updated.', 'طرح به‌روز شد.');
  String get designUpdateFailed =>
      _t('Could not update this design.', 'به‌روزرسانی طرح ممکن نشد.');
  String get shareFailed => _t(
    'Could not share this design. Please try again.',
    'اشتراک‌گذاری ممکن نشد. دوباره تلاش کنید.',
  );
  String get designsLoadFailed =>
      _t('Could not read local designs.', 'طرح‌ها خوانده نشد.');
  String get designOpenFailed =>
      _t('Could not open this design.', 'این طرح باز نشد.');
  String get addFavorite => _t('Add to favorites', 'افزودن به علاقه‌مندی');
  String get removeFavorite => _t('Remove from favorites', 'حذف از علاقه‌مندی');
  String manage(String name) => _t('Manage $name', 'مدیریت $name');

  // Customers
  String get addCustomer => _t('Add customer', 'مشتری جدید');
  String get saveCustomer => _t('Save customer', 'ذخیره مشتری');
  String get newCustomer => _t('New customer', 'ثبت مشتری جدید');
  String get editCustomer => _t('Edit customer', 'ویرایش مشتری');
  String get customerName => _t('Customer name', 'نام مشتری');
  String get phone => _t('Phone number', 'شماره تماس');
  String get phoneOptional => _t('Phone (optional)', 'شماره تماس (اختیاری)');
  String get searchCustomers =>
      _t('Search by name, phone or ID', 'جستجو بر اساس نام، شماره تماس یا ID');
  String get customerSaved =>
      _t('Customer saved on this device.', 'مشتری ذخیره شد.');
  String get customerInvalid => _t(
    'Enter a name (up to 160 characters) and a phone number of at most 64 characters.',
    'نام (حداکثر ۱۶۰ حرف) و شماره تماس (حداکثر ۶۴ حرف) را وارد کنید.',
  );
  String get recordChanged => _t(
    'Record unavailable or changed. Cancel and reopen the latest record.',
    'این رکورد تغییر کرده است. لغو کنید و دوباره باز کنید.',
  );
  String get saveFailed => _t(
    'Could not save on this device. Your entries are still here.',
    'ذخیره ممکن نشد. اطلاعات واردشده هنوز اینجاست.',
  );
  String get noCustomersTitle => _t('No customers yet', 'هنوز مشتری ثبت نشده');
  String get noCustomersBody => _t(
    'Register your first customer from the Measure tab.',
    'اولین مشتری را از بخش «ثبت اندازه» ثبت کنید.',
  );
  String get noCustomersPickBody => _t(
    'Add a customer in Customer Management first.',
    'ابتدا در بخش مدیریت مشتریان، مشتری ثبت کنید.',
  );
  String get noMatchesTitle => _t('No matches', 'نتیجه‌ای پیدا نشد');
  String get noMatchesBody =>
      _t('No matching customers.', 'مشتری مطابق جستجو پیدا نشد.');
  String get searchFailed => _t('Search failed.', 'جستجو ناموفق بود.');
  String garments(int count) => _t('$count orders', '${n(count)} لباس');
  String get customerDetails => _t('Customer details', 'جزئیات مشتری');
  String get overview => _t('Overview', 'اطلاعات کلی');
  String get measurementsTab => _t('Measurements', 'اندازه‌ها');
  String get orders => _t('Orders', 'سفارش‌ها');
  String get newOrder => _t('New order', 'سفارش جدید');
  String get recordMeasurements => _t('Record measurements', 'ثبت اندازه');
  String get noMeasurements =>
      _t('No measurements recorded yet.', 'هنوز اندازه‌ای ثبت نشده است.');
  String get recentOrders => _t('Recent orders', 'سفارش‌های اخیر');
  String customerShareText(String name, String code, String phone) => _t(
    'Customer: $name\nID: $code${phone.isEmpty ? '' : '\nPhone: $phone'}',
    'مشتری: $name\nID: $code${phone.isEmpty ? '' : '\nشماره تماس: $phone'}',
  );

  // Customer filter & combined measurement form
  String get filter => _t('Filter', 'فیلتر');
  String get filterTitle => _t('Filter customers', 'فیلتر مشتریان');
  String get customerId => _t('Customer ID', 'ID مشتری');
  String get autoId => _t('Assigned on save', 'خودکار پس از ذخیره');
  String get choose => _t('Choose', 'انتخاب کنید');
  String get priceAfn => _t('Garment price', 'قیمت لباس');
  String get switchUnit => _t('Switch unit', 'تغییر واحد');
  List<String> get garmentPresets => isFa
      ? const [
          'کرتی و پطلون',
          'دریشی',
          'واسکت',
          'چپن',
          'پیراهن و تنبان زنانه',
          'لباس مجلسی',
          'سایر',
        ]
      : const [
          'Kurta & trousers',
          'Suit',
          'Waistcoat',
          'Chapan',
          "Women's dress",
          'Formal wear',
          'Other',
        ];
  String get savedAll => _t(
    'Customer, measurements and order saved.',
    'اطلاعات مشتری، اندازه‌ها و سفارش ذخیره شد.',
  );

  // Measurements
  String measurementsTitle(int count) =>
      _t('Garment measurements ($count)', 'اندازه‌های لباس (${n(count)} مورد)');
  String get centimeters => _t('Centimeters', 'سانتی‌متر');
  String get inches => _t('Inches', 'اینچ');
  String unitShort(bool inch) =>
      inch ? _t('in', 'اینچ') : _t('cm', 'سانتی‌متر');
  String get saveMeasurements => _t('Save measurements', 'ذخیره اندازه‌ها');
  String get measurementsSaved =>
      _t('Measurements saved on this device.', 'اندازه‌ها ذخیره شد.');
  String invalidMeasurement(String label) => _t(
    '$label: enter a positive decimal number.',
    '$label: یک عدد مثبت وارد کنید.',
  );
  String get measurementsLoadFailed => _t(
    'Could not load measurements. Close and try again.',
    'اندازه‌ها بارگیری نشد. ببندید و دوباره تلاش کنید.',
  );
  String get customerChanged => _t(
    'Customer changed. Cancel and reopen the latest record.',
    'اطلاعات مشتری تغییر کرده است. لغو کنید و دوباره باز کنید.',
  );
  String get measurementsSaveFailed => _t(
    'Could not save measurements. Your entries are still here.',
    'ذخیرهٔ اندازه‌ها ممکن نشد. اطلاعات هنوز اینجاست.',
  );

  // Orders
  String get editOrder => _t('Edit order', 'ویرایش سفارش');
  String get garmentSection => _t('Garment', 'مشخصات لباس');
  String get garmentType => _t('Garment type', 'نوع لباس');
  String get quantity => _t('Quantity', 'تعداد');
  String get unitPrice => _t('Price', 'قیمت');
  String get datesSection => _t('Dates', 'تاریخ‌ها');
  String get visitDate => _t('Visit date', 'تاریخ مراجعه');
  String get deliveryDate => _t('Delivery date', 'تاریخ اخذ');
  String clearDate(String label) => _t('Clear $label', 'پاک کردن $label');
  String get styleSection =>
      _t('Requests & garment style', 'فرمایشات و مشخصات لباس');
  String get collar => _t('Collar', 'یخن');
  String get sleeve => _t('Sleeve', 'آستین');
  String get hem => _t('Hem', 'دامن');
  String get pockets => _t('Pockets', 'جیب');
  String get notes =>
      _t('Notes / customer requests', 'یادداشت / فرمایشات مشتری');
  String get saveOrder => _t('Save order', 'ثبت و ذخیره');
  String get orderSaved => _t('Order saved on this device.', 'سفارش ذخیره شد.');
  String orderInvalid(String detail) => _t(
    detail,
    'اطلاعات سفارش را بررسی کنید: نوع لباس، تعداد (۱ تا ۹۹۹۹)، قیمت و تاریخ‌ها.',
  );
  String get orderChanged => _t(
    'Order changed. Cancel and reopen the current order.',
    'سفارش تغییر کرده است. لغو کنید و دوباره باز کنید.',
  );
  String get orderSaveFailed => _t(
    'Could not save the order. Your entries are still here.',
    'ذخیرهٔ سفارش ممکن نشد. اطلاعات هنوز اینجاست.',
  );
  String get ordersLoadFailed =>
      _t('Could not load orders.', 'سفارش‌ها بارگیری نشد.');
  String get noOrdersTitle => _t('No orders yet', 'هنوز سفارشی ثبت نشده');
  String get noOrdersBody => _t(
    'Create the first order for this customer.',
    'اولین سفارش این مشتری را ثبت کنید.',
  );
  String get previewPdf => _t('Preview order PDF', 'پیش‌نمایش PDF سفارش');
  String qty(int count) => _t('Qty $count', 'تعداد ${n(count)}');
  String amount(String value) => n(value);
  String deliveryOn(String day) => _t('Delivery $day', 'اخذ ${date(day)}');
  String visitOn(String day) => _t('Visit $day', 'مراجعه ${date(day)}');
  String get snapshotNote => _t(
    'Saving this order also keeps a copy of the current measurements.',
    'با ذخیرهٔ سفارش، یک نسخه از اندازه‌های فعلی مشتری هم نگه داشته می‌شود.',
  );
  String get measurementsAtOrder =>
      _t('Measurements at order creation', 'اندازه‌ها هنگام ثبت سفارش');
  String get historyUnavailable => _t(
    'Historical measurements are unavailable for this order.',
    'اندازه‌های قبلی برای این سفارش موجود نیست.',
  );
  String get noHistory => _t(
    'No measurements were recorded when this order was created.',
    'هنگام ثبت این سفارش اندازه‌ای ثبت نشده بود.',
  );
  String get orderPdf => _t('Order PDF', 'PDF سفارش');
  String get downloadPdf => _t('Download order PDF', 'دانلود PDF سفارش');
  String get savePdf => _t('Save PDF to device', 'ذخیرهٔ PDF در دستگاه');
  String get pdfSaved =>
      _t('PDF saved to the selected location.', 'PDF ذخیره شد.');
  String get pdfSaveFailed => _t(
    'Could not save the PDF. Please try again.',
    'ذخیرهٔ PDF ممکن نشد. دوباره تلاش کنید.',
  );
  String get pdfPrepareFailed => _t(
    'Could not prepare the PDF. Close and try again.',
    'PDF آماده نشد. ببندید و دوباره تلاش کنید.',
  );

  // Settings
  String paletteName(Palette value) => switch (value) {
    Palette.royal => _t('Quraishi Royal', 'بنفش و نارنجی قریشی'),
    Palette.midnight => _t('Midnight Luxury', 'شب مجلل'),
    Palette.violet => _t('Royal Violet', 'بنفش سلطنتی'),
    Palette.obsidian => _t('Obsidian Orange', 'نارنجی شب'),
    Palette.arctic => _t('Arctic Light', 'آبی قطبی'),
    Palette.pearl => _t('Pearl Rose', 'صورتی مروارید'),
    Palette.emerald => _t('Emerald Professional', 'زمرد حرفه‌ای'),
  };
  String get appLanguageLabel => _t('App language', 'زبان برنامه');
  String get appearance => _t('Appearance', 'ظاهر برنامه');
  String get colorPalette => _t('Color palette', 'رنگ‌بندی');
  String get displayMode => _t('Display mode', 'حالت نمایش');
  String get modeSystem => _t('Auto', 'خودکار');
  String get modeLight => _t('Light', 'روشن');
  String get modeDark => _t('Dark', 'تیره');
  String get appearanceSaveFailed => _t(
    'Could not save appearance. Try again.',
    'تنظیمات ظاهر ذخیره نشد. دوباره تلاش کنید.',
  );
  String get about => _t('About', 'دربارهٔ برنامه');
  String get versionLine => _t(
    'Version 1.3.2 · Works offline on this device',
    'نسخه ${n('1.3.2')} · بدون اینترنت روی همین دستگاه کار می‌کند',
  );
  String get featuresTitle => _t('Key features', 'ویژگی‌های کلیدی برنامه');
  List<String> get features => isFa
      ? const [
          'ثبت دقیق ۱۷ اندازهٔ مهم لباس',
          'مدیریت کامل مشتریان و سفارش‌ها',
          'گالری دسته‌بندی‌شدهٔ نمونه کارها',
          'جستجوی سریع و حرفه‌ای',
          'پشتیبان‌گیری فشرده و رمزگذاری‌شده',
          'پشتیبانی از فارسی و انگلیسی',
          'اندروید، ویندوز و وب‌سایت',
        ]
      : const [
          '17 precise garment measurements',
          'Complete customer and order management',
          'Categorized design gallery',
          'Fast, smart search',
          'Compressed, encrypted backups',
          'Persian and English',
          'Android, Windows and web',
        ];

  // Backup
  String get backupTitle => _t('Backup & restore', 'پشتیبان‌گیری و بازیابی');
  String get noBackupYet =>
      _t('No backup on this device yet', 'هنوز پشتیبانی گرفته نشده');
  String lastBackup(DateTime when) =>
      _t('Last backup: ${dateTime(when)}', 'آخرین پشتیبان: ${dateTime(when)}');
  String get backupReminder => _t(
    'Back up at least once a week and keep the file on another device.',
    'هر هفته پشتیبان بگیرید و فایل را روی دستگاه دیگری نگه دارید.',
  );
  String get backedUp =>
      _t('Your workshop is backed up.', 'اطلاعات شما پشتیبان دارد.');
  String get included => _t('Included in every backup', 'در هر پشتیبان');
  String get incCustomers => _t('Customers', 'مشتریان');
  String get incMeasurements => _t('Measurements', 'اندازه‌ها');
  String get incOrders => _t('Orders & PDFs', 'سفارش‌ها و PDF');
  String get incPhotos => _t('Gallery photos', 'عکس‌های گالری');
  String get incSettings => _t('Settings', 'تنظیمات');
  String get backupExplain => _t(
    'Backups are compressed and password-encrypted into one .qtbackup file. Restoring brings everything back exactly as it was; order PDFs are rebuilt from the restored orders.',
    'همهٔ اطلاعات فشرده و با رمز در یک فایل ‎.qtbackup ذخیره می‌شود. با بازیابی، همه‌چیز دقیقاً به حالت اصلی برمی‌گردد و PDF سفارش‌ها دوباره ساخته می‌شوند.',
  );
  String get backupNow => _t('Back up now', 'پشتیبان‌گیری کامل');
  String get backupNowHint => _t(
    'Save a compressed, encrypted copy of all data',
    'ذخیرهٔ نسخهٔ فشرده و رمزدار از همهٔ اطلاعات',
  );
  String get restore => _t('Restore from backup', 'بازیابی از پشتیبان');
  String get restoreHint => _t(
    'Preview the backup, then replace this device’s data',
    'اول محتوای پشتیبان را ببینید، سپس جایگزین کنید',
  );
  String get verify => _t('Verify a backup', 'بررسی فایل پشتیبان');
  String get verifyHint => _t(
    'Check a file is complete; nothing here changes',
    'سالم بودن فایل را بررسی می‌کند؛ چیزی تغییر نمی‌کند',
  );
  String get stepCollect =>
      _t('Collecting all workshop data…', 'جمع‌آوری همهٔ اطلاعات…');
  String get stepPack =>
      _t('Compressing and encrypting…', 'فشرده‌سازی و رمزگذاری…');
  String get stepSave => _t('Saving backup file…', 'ذخیرهٔ فایل پشتیبان…');
  String get stepUnlock =>
      _t('Decrypting and decompressing…', 'باز کردن رمز و فایل فشرده…');
  String get stepCheck => _t('Checking every record…', 'بررسی همهٔ رکوردها…');
  String get stepRestore => _t('Restoring workshop…', 'بازیابی اطلاعات…');
  String get backupDownloaded => _t(
    'Backup downloaded. Copy it to another device or USB drive.',
    'پشتیبان دانلود شد. آن را به دستگاه یا فلش دیگری کپی کنید.',
  );
  String get backupSaved => _t(
    'Backup saved. Keep a copy on another device or USB drive.',
    'پشتیبان ذخیره شد. یک نسخه را روی دستگاه یا فلش دیگری نگه دارید.',
  );
  String get backupCreated => _t('Backup created', 'پشتیبان ساخته شد');
  String get backupVerified => _t('Backup verified', 'فایل پشتیبان سالم است');
  String get verifiedStatus => _t(
    'Backup is complete and readable. This device was not changed.',
    'فایل پشتیبان کامل و قابل خواندن است. چیزی در این دستگاه تغییر نکرد.',
  );
  String get restoreQuestion =>
      _t('Restore this backup?', 'این پشتیبان بازیابی شود؟');
  String get restoreWarning => _t(
    'Everything currently on this device (customers, orders, measurements and gallery photos) will be replaced. Create a backup first if you may need it.',
    'همهٔ اطلاعات فعلی این دستگاه (مشتریان، سفارش‌ها، اندازه‌ها و عکس‌ها) جایگزین می‌شود. اگر لازم دارید، اول پشتیبان بگیرید.',
  );
  String get replaceRestore => _t('Replace and restore', 'جایگزینی و بازیابی');
  String restored(int customers, int orders, int photos) => _t(
    'Workshop restored: $customers customers, $orders orders and $photos photos are back.',
    'بازیابی انجام شد: ${n(customers)} مشتری، ${n(orders)} سفارش و ${n(photos)} عکس برگشت.',
  );
  String get appearanceNotRestored =>
      _t('Appearance could not be updated.', 'تنظیمات ظاهر به‌روز نشد.');
  String get restoreFailed => _t(
    'Restore failed. Check the password and file. Nothing on this device was replaced.',
    'بازیابی ناموفق بود. رمز و فایل را بررسی کنید. هیچ اطلاعاتی جایگزین نشد.',
  );
  String get verifyFailed => _t(
    'Verification failed. Check the password and file. Keep your previous backup.',
    'بررسی ناموفق بود. رمز و فایل را بررسی کنید و پشتیبان قبلی را نگه دارید.',
  );
  String get backupFailed => _t(
    'Backup failed. Check free space and the 64 MiB backup limit.',
    'پشتیبان‌گیری ناموفق بود. فضای خالی و حد ۶۴ مگابایت را بررسی کنید.',
  );
  String get file => _t('File', 'فایل');
  String get created => _t('Created', 'تاریخ ساخت');
  String get measurementSets => _t('Measurement sets', 'اندازه‌های ثبت‌شده');
  String get dataSize => _t('Data size', 'حجم اطلاعات');
  String get backupFile => _t('Backup file', 'فایل پشتیبان');
  String smaller(int percent) =>
      _t('$percent% smaller', '${n(percent)}٪ کوچک‌تر');
  String get alreadyCompact => _t('already compact', 'از قبل فشرده');
  String get protectTitle => _t('Protect your backup', 'رمز پشتیبان');
  String get unlockTitle => _t('Unlock backup', 'باز کردن پشتیبان');
  String get protectBody => _t(
    'Use a strong password of at least 10 characters. If it is lost, the backup cannot be opened.',
    'رمز قوی با حداقل ۱۰ حرف انتخاب کنید. اگر رمز فراموش شود، پشتیبان باز نمی‌شود.',
  );
  String get unlockBody => _t(
    'Enter the password used when this backup was created. You will see what it contains before anything changes.',
    'رمزی را که هنگام ساخت پشتیبان گذاشتید وارد کنید. پیش از هر تغییری محتوای آن را می‌بینید.',
  );
  String get password => _t('Backup password', 'رمز پشتیبان');
  String get confirmPassword => _t('Confirm password', 'تکرار رمز');
  String get showPassword => _t('Show password', 'نمایش رمز');
  String get hidePassword => _t('Hide password', 'پنهان کردن رمز');
  String get createBackup => _t('Create backup', 'ساخت پشتیبان');
  String get unlock => _t('Unlock', 'باز کردن');
}
