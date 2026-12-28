package com.zhfahim.anchor.copies

import android.graphics.Typeface
import android.graphics.fonts.Font
import android.graphics.fonts.FontFamily
import android.graphics.fonts.FontStyle
import android.os.Build
import android.util.Log
import androidx.annotation.RequiresApi
import java.io.File
import java.io.RandomAccessFile

/**
 * The font in [files], one for each weight and slant or one that varies, with
 * the phone's own for letters it lacks. Without files, or before Android 10,
 * the phone's own alone.
 */
fun noteTypeface(files: List<File>): Typeface {
    if (files.isEmpty() || Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return Typeface.DEFAULT
    return try {
        familyOf(files) ?: Typeface.DEFAULT
    } catch (e: Exception) {
        Log.w("NoteCopy", "The note's font can't be used for the PDF", e)
        Typeface.DEFAULT
    }
}

@RequiresApi(Build.VERSION_CODES.Q)
private fun familyOf(files: List<File>): Typeface? {
    val fonts = files.flatMap { file ->
        if (hasWeightAxis(file)) {
            // Its bold is in the same file, which only shows when asked for.
            listOf(400, 700).map { weight ->
                Font.Builder(file).setFontVariationSettings("'wght' $weight").setWeight(weight).build()
            }
        } else {
            listOf(Font.Builder(file).build())
        }
    }.distinctBy { it.style }
    val first = fonts.firstOrNull() ?: return null
    val family = FontFamily.Builder(first)
    fonts.drop(1).forEach(family::addFont)
    return Typeface.CustomFallbackBuilder(family.build())
        .setStyle(FontStyle(FontStyle.FONT_WEIGHT_NORMAL, FontStyle.FONT_SLANT_UPRIGHT))
        .setSystemFallback("sans-serif")
        .build()
}

/** Whether the file's weight can be set, as its "fvar" table says. */
private fun hasWeightAxis(file: File): Boolean = RandomAccessFile(file, "r").use { font ->
    font.seek(4)
    repeat(font.readUnsignedShort().also { font.seek(12) }) { index ->
        font.seek(12L + index * 16)
        if (font.readInt() != FVAR) return@repeat
        font.readInt()
        val table = font.readInt().toLong() and 0xFFFFFFFFL
        font.seek(table + 4)
        val axes = table + font.readUnsignedShort()
        font.readUnsignedShort()
        val count = font.readUnsignedShort()
        val size = font.readUnsignedShort()
        return@use (0 until count).any {
            font.seek(axes + it.toLong() * size)
            font.readInt() == WGHT
        }
    }
    false
}

private const val FVAR = 0x66766172
private const val WGHT = 0x77676874
