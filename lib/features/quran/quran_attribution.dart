/// Attribution and licence text for the bundled offline Quran content.
///
/// This file is plain data only: nothing imports it and no UI renders it yet.
/// A future "about" or settings screen can display these constants verbatim.
library;

/// Short attribution line suitable for a future "about" / settings screen.
///
/// Names both upstream projects and their licences, and states the common
/// origin of the Arabic text (Tanzil's Uthmani text). Full licence texts are in
/// `lib/features/quran/README.md`.
const String kQuranAttributionText =
    'نص القرآن الكريم: مشروع Tanzil (https://tanzil.net)، عبر risan/quran-json '
    '(رخصة CC BY 3.0 للنص، وCC BY-SA 4.0 للبيانات). '
    'المرجع للبيانات الوصفية: gaitco/quran-database (رخصة MIT). '
    'كلا المصدرين يعتمدان النص العثماني من مشروع Tanzil.';

/// The Tanzil copyright notice that must accompany copies of the Quran text.
///
/// Reproduced verbatim from risan/quran-json's `/manifest.json` (Tanzil text
/// licence: Creative Commons Attribution 3.0, verbatim copies only).
const String kQuranTanzilNotice =
    'Tanzil Quran Text. Copyright (C) 2007-2021 Tanzil Project. '
    'License: Creative Commons Attribution 3.0. This copy of the Quran text '
    'is carefully produced, highly verified and continuously monitored by a '
    'group of specialists in Tanzil Project. TERMS OF USE: Permission is '
    'granted to copy and distribute verbatim copies of this text, but '
    'CHANGING IT IS NOT ALLOWED. This Quran text can be used in any website '
    'or application, provided that its source (Tanzil Project) is clearly '
    'indicated, and a link is made to tanzil.net to enable users to keep '
    'track of changes. This copyright notice shall be included in all '
    'verbatim copies of the text, and shall be reproduced appropriately in '
    'all files derived from or containing substantial portion of this text. '
    'Please check updates at: http://tanzil.net/updates/';
