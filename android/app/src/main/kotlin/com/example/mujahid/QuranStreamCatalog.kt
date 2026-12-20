package com.example.mujahid

import android.content.Context

/** Paths correspond to QuranReciter.verified in the Quran reader. */
internal object QuranStreamCatalog {
    private val paths = listOf(
        "abdulrahman-sudais/r1",
        "abdulbasit-abdulsamad/r3",
        "mishary-alafasy/r1",
        "mahmoud-husary/r1",
        "maher-muaiqly/r1",
        "yasser-dosari/r1",
    )

    fun url(context: Context, surah: Int): String {
        val index = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getLong("flutter.quran.reader.audioReciter", 0L).toInt()
            .coerceIn(paths.indices)
        return "https://cdn.mp3quran.net/audio/${paths[index]}/${"%03d".format(java.util.Locale.US, surah)}.mp3"
    }
}
