/// Arabic copy for every English string the UI renders.
///
/// Keys are the exact English literals used in the widgets; values are the
/// Arabic text. Entries may contain `{0}`, `{1}` … placeholders, in which case
/// they are matched as templates against interpolated strings (see
/// `AppLocalizations.translate`).
///
/// Keeping the source English in the code base means a missing entry degrades
/// to English instead of showing a key, and the dictionary can be extended
/// without touching a single widget.
const Map<String, String> kArabicStrings = <String, String>{
  // ---------------------------------------------------------------- shell
  'My Projects': 'مشاريعي',
  'Subscription': 'الاشتراك',
  'Admin': 'الإدارة',
  'Admin dashboard': 'لوحة الإدارة',
  'Sign out': 'تسجيل الخروج',
  'Account': 'الحساب',
  'Switch theme': 'تبديل المظهر',
  'Guest architect': 'مهندس زائر',
  'not signed in': 'غير مسجل الدخول',
  'Theme: {0}': 'المظهر: {0}',
  'System': 'النظام',
  'Light': 'فاتح',
  'Dark': 'داكن',
  'Language': 'اللغة',
  'Switch to Arabic': 'التبديل إلى العربية',
  'Switch to English': 'التبديل إلى الإنجليزية',

  // ---------------------------------------------------------------- brand
  'LAND PLANNING STUDIO': 'استوديو تخطيط الأراضي',
  'Plan the land.\nDesign the rooms.\nSee it in 3D.':
      'خطّط الأرض.\nصمّم الغرف.\nشاهدها ثلاثية الأبعاد.',
  'One workspace from plot boundary to walkthrough — on web,\nmobile and desktop.': 'مساحة عمل واحدة من حدود الأرض إلى الجولة داخل المشروع —\nعلى الويب والهاتف وسطح المكتب.',
  'Measure boundaries & auto-calculate area':
      'قِس الحدود واحسب المساحة تلقائياً',
  'Lay out the house, garden and entrance': 'وزّع المنزل والحديقة والمدخل',
  'Design rooms with structural rules': 'صمّم الغرف وفق القواعد الإنشائية',
  'Walk through the result in 3D': 'تجوّل في النتيجة ثلاثية الأبعاد',
  'Sprint 12 · Precise survey input': 'المرحلة 12 · إدخال هندسي دقيق للحدود',

  // ---------------------------------------------------------------- auth
  'Welcome back': 'مرحباً بعودتك',
  'Create your account': 'أنشئ حسابك',
  'Sign in to continue designing your projects.':
      'سجّل الدخول لمتابعة تصميم مشاريعك.',
  'Start planning your land in a couple of minutes.':
      'ابدأ تخطيط أرضك في دقيقتين.',
  'Full name': 'الاسم الكامل',
  'Email': 'البريد الإلكتروني',
  'Password': 'كلمة المرور',
  'At least 6 characters': '٦ أحرف على الأقل',
  'Remember me': 'تذكرني',
  'Forgot password?': 'نسيت كلمة المرور؟',
  'Create account': 'إنشاء حساب',
  'Sign in': 'تسجيل الدخول',
  'Sign up': 'حساب جديد',
  'or continue with': 'أو تابع باستخدام',
  'Continue with Google': 'المتابعة عبر Google',
  'Already have an account?': 'لديك حساب بالفعل؟',
  'New to ArchNova 3D?': 'جديد على ArchNova 3D؟',
  'Create one': 'أنشئ حساباً',
  'Demo access': 'الدخول التجريبي',
  'Any email works with a 6+ character password. Use an address starting with "admin" to unlock the admin dashboard.': 'أي بريد يعمل بكلمة مرور من ٦ أحرف أو أكثر. استخدم عنواناً يبدأ بـ "admin" لفتح لوحة الإدارة.',
  'Try demo': 'تجربة كمستخدم',
  'Try admin': 'تجربة كمسؤول',
  'Sign in as admin': 'الدخول كمسؤول',
  'Admin demo · admin@archnova.dev': 'حساب إدارة تجريبي · admin@archnova.dev',
  'Opening Google sign-in…': 'جارٍ فتح تسجيل الدخول عبر Google…',
  'Password reset emails are sent by Supabase. Ask an admin if you are locked out.': 'تُرسل رسائل إعادة تعيين كلمة المرور عبر Supabase. اطلب من المسؤول المساعدة إن لم تستطع الدخول.',
  'Connected to Supabase. Sign up with your email — you may need to confirm the address before the first sign in.': 'متصل بـ Supabase. سجّل ببريدك — قد تحتاج إلى تأكيد العنوان قبل أول دخول.',
  'Incorrect email or password.': 'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
  'Please choose a password with 6+ characters.':
      'اختر كلمة مرور من ٦ أحرف على الأقل.',
  'Your session expired. Please sign in again.':
      'انتهت الجلسة. سجّل الدخول مرة أخرى.',

  // ------------------------------------------------------------ dashboard
  'Loading your workspace…': 'جارٍ تحميل مساحة عملك…',
  'Refresh': 'تحديث',
  '{0},\n{1}': '{0}،\n{1}',
  'Here is where your land plans stand today.': 'هذه حالة مخططات أراضيك اليوم.',
  '{0} in progress': '{0} قيد التنفيذ',
  'Land mapped': 'مساحة مخططة',
  'across all projects': 'في جميع المشاريع',
  'Rooms': 'الغرف',
  'walls, doors & windows': 'الجدران والأبواب والنوافذ',
  '3D previews': 'معاينات ثلاثية الأبعاد',
  'open in the 3D view': 'مفتوحة في العرض ثلاثي الأبعاد',
  'Checking your plan…': 'جارٍ التحقق من خطتك…',
  '{0} plan · {1} project slots': 'خطة {0} · {1} مساحات مشاريع',
  'Unlock 3D walkthroughs, AI layout help and map drawing.': 'افتح الجولات ثلاثية الأبعاد ومساعدة الذكاء الاصطناعي والرسم على الخريطة.',
  'Could not load your projects': 'تعذّر تحميل مشاريعك',
  'The backend did not respond. Check your connection and retry.':
      'لم يستجب الخادم. تحقق من اتصالك ثم أعد المحاولة.',
  'Retry': 'إعادة المحاولة',
  'No projects yet': 'لا توجد مشاريع بعد',
  'Start by defining a plot of land — dimensions are enough to get going.':
      'ابدأ بتحديد قطعة أرض — تكفي الأبعاد للبدء.',
  'Create your first project': 'أنشئ مشروعك الأول',
  'Sprint 12 · mock workspace data': 'المرحلة 12 · بيانات تجريبية لمساحة العمل',
  'Sprint 12 · synced with Supabase': 'المرحلة 12 · متزامن مع Supabase',
  'New Project': 'مشروع جديد',
  'Define your plot by dimensions or draw it on the map, and let ArchNova calculate the buildable area.': 'حدّد قطعتك بالأبعاد أو ارسمها على الخريطة، ودع ArchNova يحسب مساحة البناء.',
  'Start planning': 'ابدأ التخطيط',

  // --------------------------------------------------------- project card
  'Planning': 'قيد التخطيط',
  'In progress': 'قيد التنفيذ',
  'Completed': 'مكتمل',
  '{0} rooms': '{0} غرف',
  'No rooms yet': 'لا غرف بعد',

  // ------------------------------------------------------- project detail
  'Project': 'المشروع',
  'Could not load this project': 'تعذّر تحميل هذا المشروع',
  'Project not found': 'المشروع غير موجود',
  'It may have been deleted, or it belongs to another account.':
      'ربما حُذف أو يخص حساباً آخر.',
  '{0} · updated {1}': '{0} · آخر تحديث {1}',
  'Land boundary': 'حدود الأرض',
  'Saved': 'محفوظة',
  'Missing': 'مفقودة',
  'Design pipeline': 'مسار التصميم',
  'Rooms can only be added once the boundary exists, so every wall is checked against real land.': 'لا يمكن إضافة الغرف إلا بعد حفظ الحدود، لذا يُفحص كل جدار مقابل الأرض الفعلية.',
  'Layout': 'التخطيط',
  'Entrance, garden and house placement': 'المدخل والحديقة وموضع المنزل',
  'Walls, doors, windows and structural rules':
      'الجدران والأبواب والنوافذ والقواعد الإنشائية',
  'Locked until the land boundary is saved': 'مقفل حتى حفظ حدود الأرض',
  'Read-only access · ask the owner to edit':
      'وصول للقراءة فقط · اطلب من المالك التعديل',
  'Start room design': 'ابدأ تصميم الغرف',
  'Open room designer · {0} rooms': 'افتح مصمم الغرف · {0} غرف',
  'Save the land boundary first': 'احفظ حدود الأرض أولاً',
  'AI layout assistant': 'مساعد التخطيط الذكي',
  'This project has no stored boundary. Recreate it with dimensions or a polygon to unlock room design.': 'لا توجد حدود محفوظة لهذا المشروع. أعد إنشاءها بالأبعاد أو بمضلع لفتح تصميم الغرف.',
  'Shape': 'الشكل',
  'Envelope': 'الإطار',
  'Area': 'المساحة',
  'Perimeter': 'المحيط',
  'Back to projects': 'رجوع إلى المشاريع',
  'data source:': 'مصدر البيانات:',
  'mock repository': 'مستودع تجريبي',
  'Supabase': 'Supabase',

  // ----------------------------------------------------------- new project
  'New project': 'مشروع جديد',
  'Define your land': 'حدّد أرضك',
  'Every ArchNova project starts with a boundary. Save it once and the room designer, layout and 3D preview unlock.': 'يبدأ كل مشروع في ArchNova بحدود. احفظها مرة واحدة ليُفتح مصمم الغرف والتخطيط والمعاينة ثلاثية الأبعاد.',
  'Project details': 'تفاصيل المشروع',
  'Name it so you can find it later.': 'أسمِه لتجده لاحقاً.',
  'Required — exact dimensions, a survey with bearings and angles, or a boundary traced corner by corner.':
      'مطلوب — أبعاد دقيقة، أو مسح بالاتجاهات والزوايا، أو حدود مرسومة زاوية بزاوية.',
  'Project name': 'اسم المشروع',
  'Name': 'الاسم',
  'Location (optional)': 'الموقع (اختياري)',
  'Required — enter exact dimensions or trace an irregular plot corner by corner.':
      'مطلوب — أدخل أبعاداً دقيقة أو ارسم قطعة غير منتظمة زاوية بزاوية.',
  'Required': 'مطلوب',
  'Ready': 'جاهز',
  'Rooms, layout & 3D': 'الغرف والتخطيط والـ3D',
  'Unlocks as soon as the boundary is saved.': 'يُفتح بمجرد حفظ الحدود.',
  'Locked': 'مقفل',
  'Unlocked': 'مفتوح',
  'Define the land first. Room design stays locked so no wall can be placed outside a real boundary.': 'حدّد الأرض أولاً. يبقى تصميم الغرف مقفلاً حتى لا يُوضع جدار خارج حدود حقيقية.',
  'Land saved with the project. The designer opens right away: rooms, walls, doors, windows, outdoor areas and a 3D view.': 'تُحفظ الأرض مع المشروع. يُفتح المصمم فوراً: الغرف والجدران والأبواب والنوافذ والمناطق الخارجية والعرض ثلاثي الأبعاد.',
  'Save land & create project': 'احفظ الأرض وأنشئ المشروع',
  'Cancel': 'إلغاء',
  'Dimensions': 'أبعاد',
  'Custom sides': 'أضلاع مخصصة',
  'Draw polygon': 'رسم مضلع',
  'Width': 'العرض',
  'Length': 'الطول',
  'Enter a width and a length greater than zero.':
      'أدخل عرضاً وطولاً أكبر من صفر.',
  'Add at least 3 corners — {0} so far.':
      'أضف ٣ زوايا على الأقل — {0} حتى الآن.',
  'The boundary is ready to save.': 'الحدود جاهزة للحفظ.',
  'Define the land boundary first.': 'حدّد حدود الأرض أولاً.',
  'Could not save the project. Please try again.':
      'تعذّر حفظ المشروع. حاول مرة أخرى.',
  '“{0}” saved · {1} of land': 'تم حفظ «{0}» · {1} من الأرض',
  'Mock repository — run with --dart-define-from-file=.env to use Supabase':
      'مستودع تجريبي — شغّل مع --dart-define-from-file=.env لاستخدام Supabase',
  'Saved to Supabase with row-level security':
      'محفوظ في Supabase مع أمان على مستوى الصف',
  '{0} · perimeter {1} m': '{0} · المحيط {1} م',
  'Drag to trace the boundary · tap to drop a corner':
      'اسحب لتتبع الحدود · انقر لإضافة زاوية',
  'Undo': 'تراجع',
  'Clear': 'مسح',
  'Draw your land boundary here': 'ارسم حدود أرضك هنا',
  'Corners': 'الزوايا',
  'No boundary yet': 'لا حدود بعد',

  // --------------------------------------------------------------- designer
  'Room designer': 'مصمم الغرف',
  'Land boundary required': 'حدود الأرض مطلوبة',
  'Rooms are only drawn on a saved boundary. Recreate the project with its land dimensions or polygon first.': 'تُرسم الغرف فقط على حدود محفوظة. أعد إنشاء المشروع بأبعاد أرضه أو بمضلع أولاً.',
  'Back to project': 'رجوع إلى المشروع',
  'PDF ready — check your downloads': 'ملف PDF جاهز — تحقق من التنزيلات',
  'Could not export the plan ({0})': 'تعذّر تصدير المخطط ({0})',
  'DXF ready — check your downloads': 'ملف DXF جاهز — تحقق من التنزيلات',
  'Could not export the DXF ({0})': 'تعذّر تصدير DXF ({0})',
  'Imported {0} rooms · {1} built. Save the plan to keep it.':
      'استُوردت {0} غرف · {1} مبنية. احفظ المخطط للاحتفاظ بها.',
  'Saved {0} rooms · {1} built': 'حُفظت {0} غرف · {1} مبنية',
  'Wall thickness {0} m · areas are gross internal measurements':
      'سماكة الجدار {0} م · المساحات داخلية إجمالية',
  '{0} · {1} land · drag to draw, tap to select':
      '{0} · {1} أرض · اسحب للرسم، انقر للاختيار',
  'Ask the AI assistant for a layout': 'اطلب تخطيطاً من المساعد الذكي',
  'Export this plan as a PDF': 'تصدير المخطط كملف PDF',
  'Export this plan as a DXF drawing': 'تصدير المخطط كرسم DXF',
  'Import a DXF drawing': 'استيراد رسم DXF',
  'Delete selection': 'حذف المحدد',
  'Clear the whole plan': 'مسح المخطط بالكامل',
  '{0} access — tap a room to inspect it.': 'وصول {0} — انقر على غرفة لفحصها.',
  'Drawing, importing and saving need editor rights.':
      'الرسم والاستيراد والحفظ تتطلب صلاحية محرر.',
  'Draw room': 'رسم غرفة',
  'Door': 'باب',
  'Window': 'نافذة',
  'Site area': 'منطقة خارجية',
  'Drag a room to move it, a corner to resize it.':
      'اسحب الغرفة لتحريكها، أو زاوية لتغيير حجمها.',
  'Drag to place the entrance, garden or drive.':
      'اسحب لإضافة المدخل أو الحديقة أو الممر.',
  'Select a room, then pick a wall.': 'اختر غرفة ثم اختر جداراً.',
  'Living': 'معيشة',
  'Bedroom': 'نوم',
  'Kitchen': 'مطبخ',
  'Bathroom': 'حمام',
  'Office': 'مكتب',
  'Garage': 'مرآب',
  'Corridor': 'ممر',
  'Entrance': 'مدخل',
  'Garden': 'حديقة',
  'Driveway': 'ممر سيارات',
  'Path': 'مسار',
  'North': 'شمال',
  'South': 'جنوب',
  'East': 'شرق',
  'West': 'غرب',

  // ------------------------------------------------------------ rules panel
  'Building rules': 'قواعد البناء',
  '{0} blocking': '{0} مانع',
  'Site areas': 'المناطق الخارجية',
  'Built': 'المبني',
  'Coverage': 'نسبة البناء',
  'Warnings': 'تحذيرات',
  'Drag on the land to draw the first room.': 'اسحب على الأرض لرسم أول غرفة.',
  'No rule violations. Walls, doors and windows all check out.':
      'لا مخالفات. جميع الجدران والأبواب والنوافذ سليمة.',
  'Read-only: you can inspect the plan and export it, but only editors and the owner can save changes.': 'قراءة فقط: يمكنك فحص المخطط وتصديره، لكن المحررين والمالك فقط يمكنهم حفظ التغييرات.',
  'Save floor plan': 'حفظ المخطط',
  'Fix blocking issues to save': 'أصلح المشاكل المانعة للحفظ',
  'Discard changes': 'تجاهل التغييرات',
  'Unsaved': 'غير محفوظ',

  // ------------------------------------------------------- rule violations
  '{0} has no door yet.': 'لا يوجد باب في {0} بعد.',
  '{0} overlaps {1}.': '{0} يتقاطع مع {1}.',
  'A single-storey plan is limited to {0} rooms.':
      'المخطط ذو الطابق الواحد محدود بـ {0} غرفة.',
  'Footprint covers {0}% of the land; keep it under {1}%.':
      'تغطي المساحة المبنية {0}٪ من الأرض؛ أبقِها دون {1}٪.',
  'A site plan is limited to {0} outdoor areas.':
      'مخطط الموقع محدود بـ {0} منطقة خارجية.',
  '{0} must be at least {1} m on each side.':
      'يجب أن يكون كل ضلع في {0} بطول {1} م على الأقل.',
  '{0} crosses the land boundary.': '{0} يتجاوز حدود الأرض.',
  '{0} keeps only {1} m from the boundary (minimum {2} m).':
      '{0} يبعد {1} م فقط عن الحدود (الحد الأدنى {2} م).',
  '{0} is {1} m²; the minimum is {2} m².':
      'مساحة {0} هي {1} م²؛ الحد الأدنى {2} م².',
  '{0} has a side of {1} m; minimum {2} m.':
      'في {0} ضلع بطول {1} م؛ الحد الأدنى {2} م.',
  '{0} in {1} is {2} m wide; allowed {3}–{4} m.':
      '{0} في {1} بعرض {2} م؛ المسموح {3}–{4} م.',
  '{0} in {1} does not fit the {2} wall ({3} m).':
      '{0} في {1} لا يتسع للجدار {2} ({3} م).',
  'Openings overlap on the {0} wall of {1}.':
      'الفتحات متداخلة على الجدار {0} في {1}.',

  // ---------------------------------------------------------- import sheet
  'Choose a DXF drawing': 'اختر رسم DXF',
  'No rooms were found in {0}. Check that the drawing uses the ROOMS layer.':
      'لم تُعثر على غرف في {0}. تحقق من أن الرسم يستخدم طبقة ROOMS.',
  'Could not read that drawing ({0})': 'تعذّر قراءة الرسم ({0})',
  'This file has no DXF group codes — it is not a DXF drawing.':
      'هذا الملف بلا رموز مجموعات DXF — ليس رسماً بصيغة DXF.',
  'Close': 'إغلاق',
  'Rooms, walls, doors, windows and outdoor areas are read back into the draft. Nothing is saved until you press Save plan.': 'تُقرأ الغرف والجدران والأبواب والنوافذ والمناطق الخارجية إلى المسودة. لا يُحفظ شيء حتى تضغط حفظ المخطط.',
  'Choose .dxf file': 'اختر ملف .dxf',
  'Load the sample plan': 'حمّل المخطط التجريبي',
  '…or paste DXF text': '…أو الصق نص DXF',
  'Handy on desktop and web when the file is already open in a text editor.':
      'مفيد على الويب وسطح المكتب عندما يكون الملف مفتوحاً في محرر نصوص.',
  'the pasted drawing': 'الرسم الملصق',
  'Analyse': 'تحليل',
  'Nothing imported yet': 'لم يُستورد شيء بعد',
  'Rule checks': 'فحص القواعد',
  '+{0} more in the rules panel after importing.':
      '+{0} أخرى في لوحة القواعد بعد الاستيراد.',
  'Import': 'استيراد',
  'Import {0} rooms': 'استيراد {0} غرف',
  'Outdoor areas': 'المناطق الخارجية',
  'Doors': 'الأبواب',
  'Windows': 'النوافذ',
  'Built area': 'المساحة المبنية',
  'Drawing analysed': 'تم تحليل الرسم',
  'No blocking errors': 'لا أخطاء مانعة',

  // ---------------------------------------------------------- subscription
  'You are on {0}. Upgrade for 3D walkthroughs, map drawing and AI layout help.': 'أنت على خطة {0}. ترقَّ للحصول على جولات ثلاثية الأبعاد ورسم الخرائط ومساعدة التخطيط بالذكاء الاصطناعي.',
  'Two months free when billed yearly': 'شهران مجاناً عند الدفع السنوي',
  'Switch to yearly and save up to {0}': 'بدّل إلى السنوي ووفّر حتى {0}',
  'Included in every plan': 'متاح في كل الخطط',
  'The core planner is always free to explore.':
      'المخطط الأساسي مجاني دائماً للتجربة.',
  'Your data, your land': 'بياناتك وأرضك',
  'Projects stay private to your account and can be exported at any time.':
      'تبقى المشاريع خاصة بحسابك ويمكن تصديرها في أي وقت.',
  'Everywhere you work': 'في كل مكان تعمل فيه',
  'Web, Android, iOS and desktop share the same workspace.':
      'الويب وأندرويد وiOS وسطح المكتب تتشارك مساحة العمل نفسها.',
  'AI planning (soon)': 'التخطيط بالذكاء الاصطناعي (قريباً)',
  'Layout suggestions that respect your boundary and structural rules.':
      'اقتراحات تخطيط تحترم حدودك وقواعد البناء.',
  'Payments are handled by Stripe Checkout. ArchNova never sees your card; you can cancel or change the card from the customer portal at any time.': 'تُعالج المدفوعات عبر Stripe Checkout. لا يرى ArchNova بطاقتك؛ ويمكنك الإلغاء أو تغيير البطاقة من بوابة العميل في أي وقت.',
  'Current': 'الحالية',
  'Most popular': 'الأكثر شيوعاً',
  'Free': 'مجاني',
  '/ month': '/ شهرياً',
  '/ year': '/ سنوياً',
  'No card required': 'لا حاجة لبطاقة',
  'Billed monthly, cancel anytime': 'فواتير شهرية، إلغاء في أي وقت',
  'Current plan': 'الخطة الحالية',
  'Opening Stripe…': 'جارٍ فتح Stripe…',
  'Upgrade to {0}': 'ترقية إلى {0}',
  'Choose {0}': 'اختر {0}',
  'You are on the {0} plan': 'أنت على خطة {0}',
  'Upgrade for 3D walkthroughs, map drawing and structural rules.':
      'ترقَّ للجولات ثلاثية الأبعاد ورسم الخرائط والقواعد الإنشائية.',
  'Thanks for supporting ArchNova 3D. Manage your billing anytime.':
      'شكراً لدعمك ArchNova 3D. يمكنك إدارة فاتورتك في أي وقت.',
  'View plans': 'عرض الخطط',
  'Manage plan': 'إدارة الخطة',
  'Free plan': 'الخطة المجانية',
  'Manage billing': 'إدارة الفاتورة',
  'Renews automatically.': 'تتجدد تلقائياً.',
  'Billed {0} · {1}': 'الفوترة {0} · {1}',
  'Monthly': 'شهرياً',
  'Yearly': 'سنوياً',
  'Active': 'نشط',
  'Trial': 'تجريبي',
  'Payment due': 'دفعة مستحقة',
  'Canceled': 'ملغاة',
  'Explorer': 'مستكشف',
  'Architect': 'معماري',
  'Studio': 'استوديو',

  // ---------------------------------------------------------------- admin
  'Platform health across every workspace · sample data':
      'حالة المنصة في كل مساحة عمل · بيانات تجريبية',
  'Platform health across every workspace · live':
      'حالة المنصة في كل مساحة عمل · مباشر',
  'Refresh metrics': 'تحديث المقاييس',
  'Metrics unavailable': 'المقاييس غير متاحة',
  'The admin source returned an error.': 'أعاد مصدر الإدارة خطأً.',
  'This route is restricted to accounts with the admin role. On mock data, sign in with an email starting with "admin" (for example admin@archnova.dev) to preview it. With Supabase, the role comes from public.users.': 'هذا المسار مخصص للحسابات ذات صلاحية المسؤول. في البيانات التجريبية سجّل ببريد يبدأ بـ "admin" (مثل admin@archnova.dev) لمعاينته. مع Supabase تأتي الصلاحية من public.users.',
  'Total users': 'إجمالي المستخدمين',
  'Total projects': 'إجمالي المشاريع',
  'Paid subscribers': 'المشتركون المدفوعون',
  'Monthly revenue': 'الإيراد الشهري',
  '+{0} this week': '+{0} هذا الأسبوع',
  '{0}% conversion': 'تحويل {0}٪',
  'MRR · excludes taxes': 'الإيراد الشهري المتكرر · بدون الضرائب',
  'New projects & sign-ups': 'مشاريع وتسجيلات جديدة',
  'Daily volume for the current week': 'الحجم اليومي لهذا الأسبوع',
  'Plan mix': 'توزيع الخطط',
  'Distribution of active accounts': 'توزيع الحسابات النشطة',
  'Paid conversion {0}%': 'التحويل المدفوع {0}٪',
  'Newest accounts': 'أحدث الحسابات',
  'Latest sign-ups across all plans': 'أحدث التسجيلات في كل الخطط',
  '{0} new': '{0} جديد',
  'Sign-ups': 'التسجيلات',
  'last 7 days': 'آخر ٧ أيام',
  'No activity yet': 'لا نشاط بعد',

  // ----------------------------------------------------------------- team
  'Team & sharing': 'الفريق والمشاركة',
  'Share project': 'مشاركة المشروع',
  'View the team': 'عرض الفريق',
  'Invite editors and viewers by email. Roles apply to this project only.':
      'ادعُ محررين ومشاهدين بالبريد. تنطبق الصلاحيات على هذا المشروع فقط.',
  'You have {0} access:': 'لديك صلاحية {0}:',
  'Could not load the team ({0})': 'تعذّر تحميل الفريق ({0})',
  'No collaborators yet. The project is yours alone.':
      'لا متعاونين بعد. المشروع لك وحدك.',
  'Invite pending': 'دعوة معلقة',
  'Invited · {0}': 'مدعو · {0}',
  'Share {0}': 'مشاركة {0}',
  'You are the {0} of this project.': 'أنت {0} هذا المشروع.',
  'Email address': 'البريد الإلكتروني',
  'Invite': 'دعوة',
  'Only the owner can invite people or change roles. Ask them if this project needs another collaborator.': 'المالك فقط يدعو الآخرين أو يغيّر الصلاحيات. اطلب منه ذلك إذا احتاج المشروع متعاوناً آخر.',
  'People with access': 'الأشخاص الذين لديهم وصول',
  'Nobody is listed yet. The first invite appears here.':
      'لا أحد في القائمة بعد. تظهر الدعوة الأولى هنا.',
  'What each role can do': 'ما يمكن لكل صلاحية فعله',
  'Pending invite': 'دعوة معلقة',
  'Remove {0}': 'إزالة {0}',
  'Invitation sent to {0} as {1}.': 'أُرسلت الدعوة إلى {0} بصلاحية {1}.',
  'Could not send the invite ({0})': 'تعذّر إرسال الدعوة ({0})',
  '{0} is now {1}.': '{0} أصبح {1}.',
  '{0} was removed.': 'تمت إزالة {0}.',
  'Owner': 'مالك',
  'Editor': 'محرر',
  'Viewer': 'مشاهد',
  'Full control, including the team and deletion':
      'تحكم كامل، بما في ذلك الفريق والحذف',
  'Can draw, import and save the plan': 'يمكنه الرسم والاستيراد وحفظ المخطط',
  'Can view and export, cannot change the plan':
      'يمكنه العرض والتصدير، دون تغيير المخطط',
  'Enter the email address to invite.': 'أدخل البريد الإلكتروني للدعوة.',
  'That does not look like an email address.':
      'هذا لا يبدو بريداً إلكترونياً صالحاً.',
  'A project has one owner. Invite as editor or viewer and transfer ownership separately.':
      'لكل مشروع مالك واحد. ادعُ كمحرر أو مشاهد وانقل الملكية بشكل منفصل.',
  '{0} already has access to this project.':
      '{0} لديه وصول بالفعل إلى هذا المشروع.',
  'This workspace is full ({0} people). Remove a collaborator first.':
      'مساحة العمل ممتلئة ({0} أشخاص). أزل أحد المتعاونين أولاً.',
  'The owner cannot be removed from a project they own.':
      'لا يمكن إزالة المالك من مشروعه.',
  'This project needs an owner. Invite a second owner before changing this role.':
      'يحتاج المشروع إلى مالك. ادعُ مالكاً ثانياً قبل تغيير هذه الصلاحية.',

  // ------------------------------------------------------------- validators
  'Email is required': 'البريد الإلكتروني مطلوب',
  'Enter a valid email address': 'أدخل بريداً إلكترونياً صالحاً',
  'Password is required': 'كلمة المرور مطلوبة',
  'Use at least 6 characters': 'استخدم ٦ أحرف على الأقل',
  'This field': 'هذا الحقل',
  '{0} must be a number': '{0} يجب أن يكون رقماً',
  '{0} must be greater than zero': '{0} يجب أن يكون أكبر من صفر',

  // ------------------------------------------------------------ formatters
  'just now': 'الآن',
  '{0} min ago': 'قبل {0} دقيقة',
  '{0} h ago': 'قبل {0} ساعة',
  'yesterday': 'أمس',
  '{0} days ago': 'قبل {0} يوم',
  '{0} mo ago': 'قبل {0} شهر',
  '{0} y ago': 'قبل {0} سنة',
  'Good morning': 'صباح الخير',
  'Good afternoon': 'مساء الخير',
  'Good evening': 'مساء الخير',

  // ---------------------------------------------------------------- shared
  'Show password': 'إظهار كلمة المرور',
  'Hide password': 'إخفاء كلمة المرور',
  'Back': 'رجوع',
  'Delete': 'حذف',
  'Save': 'حفظ',
  'Page not found': 'الصفحة غير موجودة',
  'Back to dashboard': 'رجوع إلى لوحة المشاريع',

  // --------------------------------------------------- custom side entry
  'Add side': 'إضافة ضلع',
  'Remove side': 'حذف الضلع',
  'Gap {0} m': 'الفارق {0} م',
  'Add at least three sides.': 'أضف ثلاثة أضلاع على الأقل.',
  'Every side needs a length greater than zero.':
      'كل ضلع يحتاج طولاً أكبر من صفر.',
  'The outline does not close: it ends {0} m away from the start. Check the side lengths.': 'الحدود غير مغلقة: تنتهي على بعد {0} م من نقطة البداية. تحقق من أطوال الأضلاع.',
  'The outline encloses no usable area.':
      'الشكل لا يحتوي مساحة قابلة للاستخدام.',
  'Enter the length of each side and the direction it runs, starting from the north-west corner. The outline must come back to where it started.': 'أدخل طول كل ضلع والاتجاه الذي يمتد فيه، بدءاً من الزاوية الشمالية الغربية. يجب أن تعود الحدود إلى نقطة البداية.',
  'Enter the land dimensions direction by direction — the polygon closes when north matches south and east matches west.': 'أدخل أبعاد الأرض اتجاهاً باتجاه — يُغلق المضلع عندما يتساوى الشمال مع الجنوب والشرق مع الغرب.',

  // ------------------------------------------------- precise survey (Sprint 12)
  'Precise survey': 'إدخال هندسي دقيق',
  'Sides & bearings': 'الأضلاع والاتجاهات',
  'Coordinates': 'الإحداثيات',
  'Load the L-shaped example': 'تحميل مثال الأرض على شكل L',
  'Add corner': 'إضافة زاوية',
  'Remove corner': 'حذف الزاوية',
  'Close the loop': 'إغلاق المسار',
  'Closing gap': 'فارق الإغلاق',
  'Closure': 'حالة الإغلاق',
  'Closed': 'مغلق',
  'Open': 'غير مغلق',
  'Corner angles': 'زوايا الأرض',
  'Deviation': 'زاوية الانحراف',
  'X (east)': 'س (شرق)',
  'Y (north)': 'ص (شمال)',
  'first peg': 'أول نقطة',
  'closing row': 'سطر الإغلاق',
  'Apply': 'تطبيق',
  'Side {0} · exact length': 'الضلع {0} · الطول الدقيق',
  'Side {0} is now {1} m · {2} m² · closed':
      'الضلع {0} أصبح {1} م · {2} م² · مغلق',
  'Angles add up to {0}° · (n−2)×180° = {1}°':
      'مجموع الزوايا {0}° · (n−2)×180° = {1}°',
  'Drag to trace · tap a corner': 'اسحب للتتبع · انقر لإضافة زاوية',
  'Drag to trace · tap a corner · tap a side to type its exact length':
      'اسحب للتتبع · انقر لإضافة زاوية · انقر على ضلع لكتابة طوله الدقيق',
  'Survey the boundary the way the deed writes it. Walk the sides in order, add a deviation angle when a side leans off the compass, and watch the closing gap: it has to reach 0.00 m (1 cm tolerance) before the boundary can be saved.': 'امسح الحدود كما تُكتب في الصك: سِر على الأضلاع بالترتيب، وأضف زاوية الانحراف عندما يميل الضلع عن الاتجاه الأصلي، وراقب فارق الإغلاق — يجب أن يصل إلى 0.00 م (بسماحية 1 سم) قبل حفظ الحدود.',
  'List every corner as X (east) and Y (north), starting at the first peg, then repeat the first corner on the last row to close the loop.': 'أدخل كل زاوية بإحداثي س (شرق) وص (شمال) بدءاً من أول نقطة، ثم أعد كتابة أول نقطة في السطر الأخير لإغلاق المسار.',
  'Type the surveyed length. The far corner slides along this side, the shape and the area are recalculated, and the outline has to stay closed.': 'اكتب الطول المرفوع. تنتقل الزاوية البعيدة على امتداد هذا الضلع، ويُعاد حساب الشكل والمساحة، ويجب أن تبقى الحدود مغلقة.',
  'That length pushes the corner outside the drawing area.':
      'هذا الطول يخرج بالزاوية خارج مساحة الرسم.',
  'That length breaks the boundary. Check the outline.':
      'هذا الطول يفسد الحدود. تحقق من الشكل.',
  'Enter a length greater than zero.': 'أدخل طولاً أكبر من صفر.',
  'Add at least three corners.': 'أضف ثلاث زوايا على الأقل.',
  'A boundary can have at most 12 corners.': 'الحد الأقصى للحدود 12 زاوية.',
  'The boundary needs at least three real corners.':
      'تحتاج الحدود إلى ثلاث زوايا حقيقية على الأقل.',
  'A deviation angle must stay between 0° and 89.99°.':
      'زاوية الانحراف يجب أن تكون بين 0° و89.99°.',
  'The north sides add up to {0} m but the south sides add up to {1} m — {2} m is missing before the boundary closes.': 'مجموع أطوال الشمال {0} م لا يساوي مجموع الجنوب {1} م — ينقص {2} م قبل إغلاق الحدود.',
  'The east sides add up to {0} m but the west sides add up to {1} m — {2} m is missing before the boundary closes.': 'مجموع أطوال الشرق {0} م لا يساوي مجموع الغرب {1} م — ينقص {2} م قبل إغلاق الحدود.',
  'The boundary is not closed: the last corner sits {0} m from the first.':
      'الحدود غير مغلقة: الزاوية الأخيرة تبعد {0} م عن الأولى.',
  'Two sides cross each other — check the order of the corners.':
      'ضلعان يتقاطعان — تحقق من ترتيب الزوايا.',
  'Closed with a 0.00 m gap — the boundary is ready to save.':
      'مغلق بفارق 0.00 م — الحدود جاهزة للحفظ.',

  // ------------------------------------------------------ demo accounts
  'User demo': 'حساب المستخدم التجريبي',
  'Admin demo': 'حساب الإدارة التجريبي',
  'Any email works with a 6+ character password. The two accounts below are ready to use.': 'أي بريد يعمل بكلمة مرور من ٦ أحرف أو أكثر. الحسابان أدناه جاهزان للاستخدام.',
  'Admin access unlocked': 'تم فتح صلاحية الإدارة',
  'Admins also see the platform dashboard in the sidebar.':
      'يرى المسؤولون أيضاً لوحة المنصة في القائمة الجانبية.',

  // --------------------------------------- interpolated copy (templates)
  'Bedroom {0}': 'غرفة نوم {0}',
  'Bathroom {0}': 'حمام {0}',
  'Kitchen {0}': 'مطبخ {0}',
  'Living {0}': 'معيشة {0}',
  'Office {0}': 'مكتب {0}',
  'Garage {0}': 'مرآب {0}',
  'Applied {0} rooms · {1} built': 'طُبقت {0} غرف · {1} مبنية',
  'Contingency {0}%': 'احتياطي {0}٪',
  'Total for {0}': 'الإجمالي {0}',
  '{0} doors · {1} windows': '{0} أبواب · {1} نوافذ',
  '{0} m walls · {1} rooms': 'جدران {0} م · {1} غرف',
  '{0} projects · {1} of land mapped': '{0} مشاريع · {1} من الأرض مخطط',
  '{0} rooms · {1}': '{0} غرف · {1}',
  '{0} added to {1} ({2} wall).': 'أُضيف {0} إلى {1} (جدار {2}).',
  '{0} needs at least {1} m on each side.':
      '{0} يحتاج {1} م على الأقل في كل ضلع.',
  'Drag at least {0} m to draw a room.': 'اسحب {0} م على الأقل لرسم غرفة.',
  'Land {0} m²': 'أرض {0} م²',
  'Programme inferred from a {0} m² plot.':
      'استُنتج البرنامج من أرض بمساحة {0} م².',
  'No room counts in the request, so the programme was sized for {0} m² of land.':
      'لم يحدد الطلب عدد الغرف، لذا حُدد البرنامج لأرض بمساحة {0} م².',
  'The plot cannot carry {0}, so it was left out of this proposal.':
      'الأرض لا تتسع لـ {0}، لذا استُبعد من هذا المقترح.',
  'The plot is too small to build on after the {0} m setback.':
      'الأرض صغيرة جداً للبناء بعد ارتداد {0} م.',
  'The {0} wall is too short for an opening.':
      'الجدار {0} أقصر من أن يحمل فتحة.',
  'The request mentions {0} m² but the saved land is {1} m²; the saved boundary wins.':
      'يذكر الطلب {0} م² بينما الأرض المحفوظة {1} م²؛ تُعتمد الحدود المحفوظة.',
  'The drawing boundary matches this project’s land ({0} × {1} m).':
      'حدود الرسم تطابق أرض هذا المشروع ({0} × {1} م).',
  'Imported {0} rooms and {1} outdoor areas. Save the plan to keep them.':
      'استُوردت {0} غرف و{1} مناطق خارجية. احفظ المخطط للاحتفاظ بها.',
  '{0} access — tap a room to inspect it. Drawing, importing and saving need editor rights.': 'وصول {0} — انقر على غرفة لفحصها. الرسم والاستيراد والحفظ تتطلب صلاحية محرر.',
  'You have {0} access: {1}.': 'لديك صلاحية {0}: {1}.',
  'You are now on {0}.': 'أنت الآن على {0}.',
  '{0} reviews your brief on the server. The key never reaches this device.':
      'يراجع {0} طلبك على الخادم. لا يصل المفتاح إلى هذا الجهاز أبداً.',
  'Write it in Arabic or English. The assistant places every room inside your {0} boundary.': 'اكتب طلبك بالعربية أو الإنجليزية. يضع المساعد كل غرفة داخل حدود أرضك ({0}).',
  'Only the ground floor is generated for now; the rest of the {0}-storey brief is kept for a later pass.': 'يُولَّد الطابق الأرضي فقط حالياً؛ ويُحفظ باقي المبنى ({0} طوابق) لجولة لاحقة.',
  'A {0} m corridor runs between the living side and the bedrooms, so every private room opens onto circulation instead of another room.': 'يمر ممر بطول {0} م بين جهة المعيشة وغرف النوم، لتفتح كل غرفة خاصة على حركة بدل غرفة أخرى.',
  '≈ {0} / month · save {1}%': '≈ {0} / شهرياً · وفّر {1}٪',
  'v{0} · Sprint 12': 'v{0} · المرحلة 12',
  '{0} · Sprint 12': '{0} · المرحلة 12',
  "Your account does not have the admin role.": 'حسابك لا يملك صلاحية الإدارة.',
  "That address already has access to this project.":
      'هذا البريد لديه صلاحية على المشروع بالفعل.',
  "That collaborator is gone.": 'لم يعد هذا المتعاون موجوداً.',
  "Only the project owner can manage the team.":
      'مالك المشروع وحده يدير الفريق.',
  "The team change did not save ({0}).": 'لم يُحفظ تغيير الفريق ({0}).',
  "Reset link sent to {0}. Check the inbox and spam folder.":
      'أُرسل رابط إعادة التعيين إلى {0}. تفقّد البريد ومجلد الرسائل المزعجة.',
  "Enter your email address first, then tap \"Forgot password?\".":
      'أدخل بريدك أولاً ثم اضغط «نسيت كلمة المرور؟».',
  'Could not send the reset email. Please try again.':
      'لم يُرسل بريد إعادة التعيين. حاول مرة أخرى.',
  'Could not load platform metrics ({0}).': 'لم تُحمّل مؤشرات المنصة ({0}).',
  'The admin_overview function is missing. Apply the Sprint 5 migration.':
      'دالة admin_overview غير موجودة. طبّق ترحيل المرحلة 5.',
  'The admin_overview function returned an unexpected payload.':
      'أعادت دالة admin_overview بيانات غير متوقعة.',
  'The saved plan could not be reloaded.': 'لم تُحمّل الخطة المحفوظة.',
  'The new project could not be reloaded.': 'لم يُحمّل المشروع الجديد.',
  'The backend did not return the new project.':
      'لم يُرجع الخادم المشروع الجديد.',
  'Billing is not configured yet: deploy the stripe-checkout function.':
      'الفوترة غير مُهيّأة: انشر دالة stripe-checkout.',
  'Billing is not configured yet: deploy the stripe-portal function.':
      'الفوترة غير مُهيّأة: انشر دالة stripe-portal.',
  '{0}-storey': '{0} طوابق',

  // Generic unit templates. They sit last so specific copy above wins.
  '{0} × {1} m': '{0} × {1} م',
  '{0} m²': '{0} م²',
  '{0} m': '{0} م',
  '{0}%': '{0}٪',

  // ------------------------------------------------- assistant and 3D view
  'Describe the home you want': 'صِف المنزل الذي تريده',
  'Layout assistant': 'مساعد التخطيط',
  'How it was generated': 'كيف وُلّد هذا المخطط',
  'How the assistant works': 'كيف يعمل المساعد',
  'Layouts are a starting point, not a permit drawing. Every proposal is checked by the same building rules as the editor before it can be applied.': 'المخططات نقطة بداية وليست رسماً معتمداً. يُفحص كل مقترح بنفس قواعد البناء المطبقة في المحرر قبل اعتماده.',
  'Open assistant settings': 'افتح إعدادات المساعد',
  'Proposal': 'المقترح',
  'Regenerate': 'توليد جديد',
  'Discard': 'تجاهل',
  'Estimated cost': 'التكلفة التقديرية',
  'Indicative only — real prices come from your contractor and local rates.':
      'تقديرية فقط — الأسعار الفعلية تأتي من مقاولك والأسعار المحلية.',
  'Draw a room in 2D and it appears here in 3D.':
      'ارسم غرفة في المسقط ثنائي الأبعاد وستظهر هنا ثلاثية الأبعاد.',
  'drag to orbit · scroll to zoom': 'اسحب للدوران · مرّر للتكبير',
  'Save the land boundary first to unlock room design.':
      'احفظ حدود الأرض أولاً لفتح تصميم الغرف.',
  'One workspace from plot boundary to walkthrough — on web, mobile and desktop.': 'مساحة عمل واحدة من حدود الأرض إلى الجولة ثلاثية الأبعاد — على الويب والجوال وسطح المكتب.',

  // ------------------------------------------------- remaining param copy
  '2D': 'ثنائي الأبعاد',
  '3D': 'ثلاثي الأبعاد',
  'Apply to plan': 'تطبيق على المخطط',
  'Your request': 'طلبك',
  'Got it': 'فهمت',
  'Projects': 'المشاريع',
  'Subtotal': 'المجموع الفرعي',
  'Finishes and services': 'التشطيبات والخدمات',
  'Outdoor works': 'الأعمال الخارجية',
  'Structure and envelope': 'الهيكل والغلاف',
  'Prices are computed locally': 'تُحسب الأسعار محلياً',
  'The app checks every plan': 'التطبيق يفحص كل مخطط',
  'You describe the home': 'أنت تصف المنزل',
  'The assistant designs inside a saved boundary. Recreate the project with its dimensions or polygon first.': 'يصمم المساعد داخل حدود محفوظة. أعد إنشاء المشروع بأبعاده أو بمضلع أولاً.',
  'e.g. 3 bedrooms, kitchen, living room, on 300 m²':
      'مثال: ٣ غرف نوم، مطبخ، صالة معيشة، على ٣٠٠ م²',
  'name@studio.com': 'name@studio.com',
  'you@studio.com': 'you@studio.com',
  'Ava Stone': 'Ava Stone',
  'Boulder, CO': 'بولدر، كولورادو',
  'Cascade Courtyard House': 'بيت الفناء المتدرج',
  'Billing is not configured yet.': 'الفوترة غير مهيأة بعد.',
  'Could not open the billing portal.': 'تعذّر فتح بوابة الفوترة.',
  'Stripe checkout failed. Please try again.': 'فشل دفع Stripe. حاول مرة أخرى.',
  'This plan is not billed through Stripe yet.':
      'هذه الخطة لا تُفوتر عبر Stripe بعد.',
  'Mon': 'الاثنين',
  'Tue': 'الثلاثاء',
  'Wed': 'الأربعاء',
  'Thu': 'الخميس',
  'Fri': 'الجمعة',
  'Sat': 'السبت',
  'Sun': 'الأحد',

  'Good morning, {0}': 'صباح الخير، {0}',
  'Good afternoon, {0}': 'مساء الخير، {0}',
  'Good evening, {0}': 'مساء الخير، {0}',

  'Rectangle': 'مستطيل',
  'Free polygon': 'مضلع حر',
  'm': 'م',

  '{0} · {1} corners': '{0} · {1} زوايا',

  'Unassigned': 'غير مسند',
  // Generic "A · B" composition. Last entry on purpose: more specific
  // templates above win, and each half is translated before this runs.
  '{0} · {1}': '{0} · {1}',

  // ------------------------------------------------- subscription plans
  'Sketch your first plot and get a feel for the planner.':
      'ارسم أول قطعة أرض لترى كيف يعمل المخطط.',
  'Everything you need for client-ready residential plans.':
      'كل ما تحتاجه لمخططات سكنية جاهزة للعميل.',
  'Built for teams shipping multiple builds per month.':
      'مصمم لفرق تنفذ عدة مشاريع شهرياً.',
  '2 projects, 2D plans and 3D previews. Upgrade when you need more.': 'مشروعان، مخططات ثنائية الأبعاد ومعاينات ثلاثية الأبعاد. ترقَّ عند الحاجة.',
  '2 land projects': 'مشروعا أرض',
  'Plot dimensions + automatic area': 'أبعاد القطعة + حساب المساحة تلقائياً',
  '2D room layout': 'تخطيط الغرف ثنائي الأبعاد',
  'Community support': 'دعم المجتمع',
  '25 land projects': '٢٥ مشروع أرض',
  'Map drawing + boundary import': 'رسم الخريطة + استيراد الحدود',
  '3D walkthrough previews': 'جولات معاينة ثلاثية الأبعاد',
  'Structural rule checks': 'فحص القواعد الإنشائية',
  'Export PDF & DXF': 'تصدير PDF وDXF',
  'Priority email support': 'دعم بالبريد بأولوية',
  'Unlimited projects': 'مشاريع بلا حدود',
  'Team workspaces & roles': 'مساحات فرق وأدوار',
  'AI layout suggestions (beta)': 'اقتراحات تخطيط بالذكاء الاصطناعي (تجريبي)',
  'Custom rule sets per region': 'قواعد مخصصة لكل منطقة',
  'API + webhooks': 'API + webhooks',
  'Dedicated success manager': 'مدير نجاح مخصص',

  'Ends on {0}': 'ينتهي في {0}',
  'Renews on {0}': 'يتجدد في {0}',

  'Ends on {0}.': 'ينتهي في {0}.',
  'Renews on {0}.': 'يتجدد في {0}.',
  'monthly': 'شهرياً',
  'yearly': 'سنوياً',

  // ------------------------------------------- 3D view and detail footer
  'Zoom in': 'تكبير',
  'Zoom out': 'تصغير',
  'Reset view': 'إعادة ضبط العرض',
  '{0} rooms planned · {1} built · data source: {2}':
      '{0} غرفة مخططة · {1} مبني · مصدر البيانات: {2}',

  // ------------------------------------------- AI assistant (demo engine)
  'Demo mode': 'وضع تجريبي',
  'Cloud engine': 'المحرك السحابي',
  'How it works': 'كيف يعمل',
  'Running the bundled engine — no key, no network.':
      'يعمل المحرك المضمّن — بلا مفتاح ولا اتصال بالشبكة.',
  'No room counts detected — using a programme sized for this plot':
      'لم يتم التعرف على عدد الغرف — جارٍ استخدام برنامج مناسب لمساحة الأرضية.',
  'Detected programme': 'البرنامج المكتشف',
  'Suggest a layout for this plot': 'اقترح مخططاً لهذه الأرضية',
  'Designing…': 'جارٍ التصميم…',
  '3 bedroom family home with a kitchen, living room and garage':
      'منزل عائلي بثلاث غرف نوم مع مطبخ وصالة وجراج',
  'Two bedrooms, a small office and a garden': 'غرفتا نوم ومكتب صغير وحديقة',
  'living room': 'غرفة معيشة',
  '{0} living rooms': '{0} غرف معيشة',
  'kitchen': 'مطبخ',
  '{0} kitchens': '{0} مطابخ',
  'bedroom': 'غرفة نوم',
  '{0} bedrooms': '{0} غرف نوم',
  'bathroom': 'حمام',
  '{0} bathrooms': '{0} حمامات',
  'office': 'مكتب',
  '{0} offices': '{0} مكاتب',
  'garage': 'جراج',
  '{0} garages': '{0} جراجات',

  // Singular programme entries ("1 kitchen") produced by DesignBrief.
  '1 living room': 'غرفة معيشة واحدة',
  '1 kitchen': 'مطبخ واحد',
  '1 bedroom': 'غرفة نوم واحدة',
  '1 bathroom': 'حمام واحد',
  '1 office': 'مكتب واحد',
  '1 garage': 'جراج واحد',
};
