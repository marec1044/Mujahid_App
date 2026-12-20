/// Corrects the rounded-zero mark in Uthmani text for display with KFGQPC Hafs.
///
/// The bundled source uses U+06DF (Arabic small high rounded zero) where the
/// reader expects a sukun. The Hafs font draws it as an unwanted open circle.
/// This one-for-one display substitution keeps the source data unchanged and
/// preserves all other annotation and waqf characters.
String normalizeUthmaniSukun(String text) =>
    text.replaceAll('\u06DF', '\u0652');
