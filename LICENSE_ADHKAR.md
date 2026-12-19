# Adhkar data licence and attribution

`assets/data/adhkar.json` contains 302 adhkar entries across 14 sections.
The original entries were maintained from [Kingaoi/Hisn](https://github.com/Kingaoi/Hisn)
(`src/data.ts`, MIT licensed); 4 additional entries (`s-9`, `s-10`, `ap-5`, `ap-6`)
are maintained locally in this repository. Fields were mapped as: section title →
`category`, `count` → `repeatCount`, `source` → `source`, `virtue` → `virtue`
(nullable). The source's optional `note` field is not stored because the app's
Adhkar table has no matching column.

The additional entries were derived from the Hisn al-Muslim collection
("حصن المسلم") as republished in
[Jaguar16/open-hadith-data](https://github.com/Jaguar16/open-hadith-data)
(`04_hisn_al_muslim.json`), whose records include the Arabic text and the
English source references. The upstream licence for that dataset is recorded
in its `source` field; it is intended for non-commercial use.
